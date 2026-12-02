-- Cash on pickup (COD) as a second payment method.
-- COD orders: payment_method = 'Cash on pickup', payment_status stays 'Unpaid' until staff
-- collect the cash and mark it paid in /admin (review_payment 'approve'). No slip needed.
-- Capped at 300.000 VND per store order to limit no-show stock holding.

begin;

drop function if exists public.place_order(jsonb, jsonb, text, text, text);

create or replace function public.place_order(
  p_items jsonb,
  p_slots jsonb,
  p_customer_name text,
  p_customer_phone text,
  p_notes text default null,
  p_payment_method text default 'bank_transfer'
)
returns table (reservation_code text, store_name text, total_amount numeric, bakery_id int)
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
      reservation_code, auth_user_id, bakery_id, total_amount, reservation_status,
      payment_method, payment_status, special_instructions, created_at,
      customer_name, customer_email, customer_phone, store_name, pickup_slot, items_summary, items_json)
    values (
      v_code, v_uid, v_store.id, v_total, 'Reserved',
      v_method, 'Unpaid', v_notes, (now() at time zone 'UTC'),
      v_name, v_email, v_phone, v_store.name, v_slot, v_summary, v_items)
    returning id into v_res_id;

    insert into public.reservation_items (reservation_id, food_box_id, box_name, unit_price, quantity, subtotal)
    select v_res_id, f.id, f.name, f.price, c.qty, f.price * c.qty
      from _cart c join public.food_boxes f on f.id = c.id
     where f.bakery_id = v_store.id;

    update public.food_boxes f set available_qty = f.available_qty - c.qty
      from _cart c where c.id = f.id and f.bakery_id = v_store.id;

    reservation_code := v_code; store_name := v_store.name; total_amount := v_total; bakery_id := v_store.id;
    return next;
  end loop;
end;
$$;
revoke all on function public.place_order(jsonb, jsonb, text, text, text, text) from public, anon;
grant execute on function public.place_order(jsonb, jsonb, text, text, text, text) to authenticated;

-- Slips are only for bank transfers.
create or replace function private.reject_cod_slip()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.slip_path is distinct from old.slip_path and new.payment_method = 'Cash on pickup' then
    raise exception 'This order is paid in cash at pickup — no slip needed.' using errcode = 'P0001';
  end if;
  return new;
end; $$;
drop trigger if exists reservations_reject_cod_slip on public.reservations;
create trigger reservations_reject_cod_slip
  before update of slip_path on public.reservations
  for each row execute function private.reject_cod_slip();

commit;
