-- One payment per checkout.
-- A multi-store cart becomes one order per store (separate counter pickups), but the
-- customer pays once: all orders from one checkout share a checkout_ref, the bank transfer
-- uses that reference and the grand total, one slip covers them all, and admin review
-- applies to the whole group. Cash on pickup stays per store order.

begin;

alter table public.reservations add column if not exists checkout_ref text;
create index if not exists reservations_checkout_ref_idx on public.reservations (checkout_ref);

drop function if exists public.place_order(jsonb, jsonb, text, text, text, text);

create or replace function public.place_order(
  p_items jsonb,
  p_slots jsonb,
  p_customer_name text,
  p_customer_phone text,
  p_notes text default null,
  p_payment_method text default 'bank_transfer'
)
returns table (reservation_code text, store_name text, total_amount numeric, bakery_id int, checkout_ref text)
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_uid   uuid := (select auth.uid());
  v_email text := lower((select auth.jwt()) ->> 'email');
  v_name  text := btrim(coalesce(p_customer_name, ''));
  v_phone text := regexp_replace(coalesce(p_customer_phone, ''), '\s', '', 'g');
  v_notes text := nullif(left(btrim(coalesce(p_notes, '')), 300), '');
  v_open  int;
  v_store record;
  v_item  record;
  v_code  text;
  v_total numeric;
  v_res_id int;
  v_items jsonb;
  v_summary text;
  v_slot text;
  v_method text;
  v_ref text;
  v_cod_max constant numeric := 300000;
begin
  if v_uid is null or v_email is null then
    raise exception 'Please sign in to place an order.' using errcode = '28000';
  end if;
  v_method := case p_payment_method
                when 'bank_transfer' then 'Bank transfer'
                when 'cod' then 'Cash on pickup'
              end;
  if v_method is null then
    raise exception 'Please choose a payment method.' using errcode = '22023';
  end if;
  if char_length(v_name) not between 1 and 80 then
    raise exception 'Please enter your name.' using errcode = '22023';
  end if;
  if v_phone !~ '^\+?[0-9]{9,15}$' then
    raise exception 'Please enter a valid phone number.' using errcode = '22023';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 20 then
    raise exception 'Your cart is empty.' using errcode = '22023';
  end if;

  -- Anti-hoarding: at most 3 open (unpaid / checking) orders per customer.
  select count(*) into v_open from public.reservations
   where auth_user_id = v_uid and payment_status in ('Unpaid', 'Checking')
     and coalesce(reservation_status, '') not in ('Cancelled', 'Received');
  if v_open >= 3 then
    raise exception 'You already have 3 orders waiting for payment. Please pay or wait for verification first.' using errcode = 'P0001';
  end if;

  -- Normalise the cart: merge duplicate ids, validate quantities.
  drop table if exists pg_temp._cart;
  create temporary table _cart on commit drop as
  select (e ->> 'id')::int as id, sum((e ->> 'qty')::int) as qty
    from jsonb_array_elements(p_items) e
   group by 1;
  if exists (select 1 from _cart where id is null or qty is null or qty < 1 or qty > 20) then
    raise exception 'Invalid quantity in cart.' using errcode = '22023';
  end if;

  -- Lock the product rows so concurrent checkouts can't oversell.
  perform 1 from public.food_boxes f join _cart c on c.id = f.id for update of f;

  for v_item in
    select c.id, c.qty, f.name, f.available_qty, f.is_active, f.expiry_date
      from _cart c left join public.food_boxes f on f.id = c.id
  loop
    if v_item.name is null or coalesce(v_item.is_active, 0) <> 1 then
      raise exception 'An item in your cart is no longer available.' using errcode = 'P0001';
    end if;
    if v_item.expiry_date is not null and v_item.expiry_date < current_date then
      raise exception '"%" has passed its best-before date and was removed from sale.', v_item.name using errcode = 'P0001';
    end if;
    if v_item.available_qty < v_item.qty then
      raise exception 'Only % left of "%". Please update your cart.', v_item.available_qty, v_item.name using errcode = 'P0001';
    end if;
  end loop;

  -- One payment reference for the whole checkout (all store orders share it).
  loop
    v_ref := 'PAY-' || to_char(now() at time zone 'Asia/Ho_Chi_Minh', 'YYMMDD') || '-' ||
             upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
    exit when not exists (select 1 from public.reservations r where r.checkout_ref = v_ref);
  end loop;

  -- One reservation per store (each store is a separate counter pickup).
  for v_store in
    select b.id, b.name
      from public.bakeries b
     where b.id in (select f.bakery_id from public.food_boxes f join _cart c on c.id = f.id)
     order by b.id
  loop
    v_slot := left(btrim(coalesce(p_slots ->> v_store.id::text, '')), 60);
    if v_slot = '' then
      raise exception 'Please choose a pickup window for %.', v_store.name using errcode = '22023';
    end if;

    select sum(f.price * c.qty),
           jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'qty', c.qty, 'price', f.price,
                                        'subtotal', f.price * c.qty, 'image_url', f.image_url) order by f.id),
           string_agg(f.name || ' x' || c.qty, '; ' order by f.id)
      into v_total, v_items, v_summary
      from _cart c join public.food_boxes f on f.id = c.id
     where f.bakery_id = v_store.id;

    if v_method = 'Cash on pickup' and v_total > v_cod_max then
      raise exception 'Cash on pickup is available for orders up to 300.000₫ per store. Please pay by bank transfer for this order.' using errcode = 'P0001';
    end if;

    -- Unguessable code: NRN-YYMMDD-XXXXXXXX (8 hex chars from a v4 UUID).
    loop
      v_code := 'NRN-' || to_char(now() at time zone 'Asia/Ho_Chi_Minh', 'YYMMDD') || '-' ||
                upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
      exit when not exists (select 1 from public.reservations r where r.reservation_code = v_code);
    end loop;

    insert into public.reservations (
      reservation_code, checkout_ref, auth_user_id, bakery_id, total_amount, reservation_status,
      payment_method, payment_status, special_instructions, created_at,
      customer_name, customer_email, customer_phone, store_name, pickup_slot, items_summary, items_json)
    values (
      v_code, v_ref, v_uid, v_store.id, v_total, 'Reserved',
      v_method, 'Unpaid', v_notes, (now() at time zone 'UTC'),
      v_name, v_email, v_phone, v_store.name, v_slot, v_summary, v_items)
    returning id into v_res_id;

    insert into public.reservation_items (reservation_id, food_box_id, box_name, unit_price, quantity, subtotal)
    select v_res_id, f.id, f.name, f.price, c.qty, f.price * c.qty
      from _cart c join public.food_boxes f on f.id = c.id
     where f.bakery_id = v_store.id;

    update public.food_boxes f set available_qty = f.available_qty - c.qty
      from _cart c where c.id = f.id and f.bakery_id = v_store.id;

    reservation_code := v_code; store_name := v_store.name; total_amount := v_total; bakery_id := v_store.id; checkout_ref := v_ref;
    return next;
  end loop;
end;
$$;
revoke all on function public.place_order(jsonb, jsonb, text, text, text, text) from public, anon;
grant execute on function public.place_order(jsonb, jsonb, text, text, text, text) to authenticated;

-- Orders that belong to the same payment as p_res_id (just itself if it has no checkout_ref).
create or replace function private.payment_group(p_res_id int)
returns setof public.reservations
language sql stable security definer set search_path = '' as $$
  select r2.* from public.reservations r1
    join public.reservations r2
      on (r1.checkout_ref is not null and r2.checkout_ref = r1.checkout_ref
          and r2.auth_user_id is not distinct from r1.auth_user_id
          and r2.payment_method = r1.payment_method)
      or r2.id = r1.id
   where r1.id = p_res_id;
$$;
revoke all on function private.payment_group(int) from public, anon, authenticated;

create or replace function public.submit_payment_slip(p_code text, p_path text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_res public.reservations%rowtype;
  v_total numeric;
begin
  if v_uid is null then
    raise exception 'Please sign in.' using errcode = '28000';
  end if;
  select * into v_res from public.reservations
   where reservation_code = upper(btrim(p_code)) and auth_user_id = v_uid
   for update;
  if not found then
    raise exception 'Order not found.' using errcode = 'P0002';
  end if;
  if v_res.payment_method = 'Cash on pickup' then
    raise exception 'This order is paid in cash at pickup — no slip needed.' using errcode = 'P0001';
  end if;
  if v_res.payment_status = 'Paid' then
    raise exception 'This order is already paid.' using errcode = 'P0001';
  end if;
  if coalesce(v_res.reservation_status, '') = 'Cancelled' then
    raise exception 'This order was cancelled.' using errcode = 'P0001';
  end if;
  if p_path is null or p_path not like v_uid::text || '/' || v_res.reservation_code || '/%' then
    raise exception 'Invalid slip file.' using errcode = '22023';
  end if;
  if not exists (select 1 from storage.objects o
                  where o.bucket_id = 'payment-slips' and o.name = p_path and o.owner_id = v_uid::text) then
    raise exception 'Slip upload not found. Please upload again.' using errcode = 'P0002';
  end if;

  -- One slip covers every unpaid order in this checkout.
  update public.reservations r
     set slip_path = p_path, slip_uploaded_at = now(), payment_status = 'Checking', payment_note = null
   where r.id in (select g.id from private.payment_group(v_res.id) g)
     and r.payment_status <> 'Paid' and coalesce(r.reservation_status, '') <> 'Cancelled';

  select sum(g.total_amount) into v_total from private.payment_group(v_res.id) g
   where coalesce(g.reservation_status, '') <> 'Cancelled';
  insert into public.payments (reservation_id, payment_method, gateway_provider, transaction_reference, amount, payment_status, created_at)
  values (v_res.id, 'Bank transfer', 'manual_slip', p_path, v_total, 'Checking', now());

  return 'Checking';
end;
$$;
revoke all on function public.submit_payment_slip(text, text) from public, anon;
grant execute on function public.submit_payment_slip(text, text) to authenticated;

create or replace function public.review_payment(p_code text, p_action text, p_note text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_res public.reservations%rowtype;
  v_note text := nullif(left(btrim(coalesce(p_note, '')), 300), '');
  v_ids int[];
begin
  if not (select private.is_admin()) then
    raise exception 'Admins only.' using errcode = '42501';
  end if;
  select * into v_res from public.reservations
   where reservation_code = upper(btrim(p_code)) for update;
  if not found then
    raise exception 'Order not found.' using errcode = 'P0002';
  end if;

  -- Bank transfers are reviewed per payment (whole checkout); cash is per store order.
  if v_res.payment_method = 'Cash on pickup' then
    v_ids := array[v_res.id];
  else
    select array_agg(g.id) into v_ids from private.payment_group(v_res.id) g
     where coalesce(g.reservation_status, '') <> 'Cancelled';
  end if;

  if p_action = 'approve' then
    update public.reservations
       set payment_status = 'Paid', reservation_status = 'Received', payment_note = v_note,
           verified_at = now(), verified_by = v_uid
     where id = any (v_ids) and payment_status <> 'Paid';
    update public.payments set payment_status = 'Paid'
     where reservation_id = any (v_ids) and payment_status = 'Checking';
    return 'Paid';
  elsif p_action = 'reject' then
    if v_note is null then
      raise exception 'Please give the customer a reason.' using errcode = '22023';
    end if;
    if v_res.payment_status = 'Paid' then
      raise exception 'This order is already marked as paid.' using errcode = 'P0001';
    end if;
    update public.reservations
       set payment_status = 'Unpaid', reservation_status = 'Reserved', payment_note = v_note,
           verified_at = now(), verified_by = v_uid
     where id = any (v_ids) and payment_status <> 'Paid';
    update public.payments set payment_status = 'Unpaid'
     where reservation_id = any (v_ids) and payment_status = 'Checking';
    return 'Unpaid';
  end if;
  raise exception 'Unknown action.' using errcode = '22023';
end;
$$;
revoke all on function public.review_payment(text, text, text) from public, anon;
grant execute on function public.review_payment(text, text, text) to authenticated;

-- Lookup: for the owner, also the payment reference, grand total and each store order in it.
drop function if exists public.get_reservation_by_code(text);
create function public.get_reservation_by_code(p_code text)
returns table (
  reservation_code text, customer_first_name text, store_name text, bakery_id int,
  pickup_slot text, items_json jsonb, total_amount numeric, payment_method text,
  payment_status text, reservation_status text, payment_note text,
  slip_uploaded boolean, created_at timestamptz, is_mine boolean, has_review boolean,
  checkout_ref text, payment_total numeric, payment_orders jsonb
)
language sql
stable
security definer
set search_path = ''
as $$
  select r.reservation_code::text,
         split_part(btrim(coalesce(r.customer_name, '')), ' ', 1),
         r.store_name, r.bakery_id, r.pickup_slot, r.items_json, r.total_amount,
         r.payment_method::text, r.payment_status::text, r.reservation_status::text,
         case when m.mine then r.payment_note end,
         r.slip_path is not null,
         r.created_at at time zone 'UTC',
         m.mine,
         exists (select 1 from public.feedback f where f.reservation_id = r.id),
         case when m.mine then r.checkout_ref end,
         case when m.mine then (select sum(g.total_amount) from private.payment_group(r.id) g
                                 where coalesce(g.reservation_status, '') <> 'Cancelled') end,
         case when m.mine then (select jsonb_agg(jsonb_build_object(
                                   'code', g.reservation_code, 'store', g.store_name, 'slot', g.pickup_slot,
                                   'total', g.total_amount, 'payment_status', g.payment_status::text,
                                   'status', g.reservation_status) order by g.bakery_id)
                                  from private.payment_group(r.id) g) end
    from public.reservations r
    cross join lateral (select r.auth_user_id is not null and r.auth_user_id = (select auth.uid()) as mine) m
   where r.reservation_code = upper(btrim(p_code))
   limit 1;
$$;
revoke all on function public.get_reservation_by_code(text) from public;
grant execute on function public.get_reservation_by_code(text) to anon, authenticated;

drop function if exists public.my_orders();
create function public.my_orders()
returns table (reservation_code text, store_name text, pickup_slot text, total_amount numeric,
               payment_status text, reservation_status text, payment_note text, created_at timestamptz,
               payment_method text, checkout_ref text)
language sql stable security invoker set search_path = '' as $$
  select r.reservation_code::text, r.store_name, r.pickup_slot, r.total_amount,
         r.payment_status::text, r.reservation_status::text, r.payment_note,
         r.created_at at time zone 'UTC', r.payment_method::text, r.checkout_ref
    from public.reservations r
   where r.auth_user_id = (select auth.uid())
   order by r.created_at desc
   limit 50;
$$;
revoke all on function public.my_orders() from public, anon;
grant execute on function public.my_orders() to authenticated;

commit;
