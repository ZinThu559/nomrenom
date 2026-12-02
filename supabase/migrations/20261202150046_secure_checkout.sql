-- =============================================================================
-- NomReNom: secure checkout + manual bank-transfer verification + RLS lockdown
--
-- Flow: customer (signed in) -> place_order() -> pays by bank transfer ->
--       uploads slip to private storage -> submit_payment_slip() -> admin
--       reviews in /admin -> review_payment('approve' | 'reject').
--
-- Status values stay compatible with the Google Sheets sync daemon:
--   payment_status: Unpaid -> Checking -> Paid   (rejected => back to Unpaid + payment_note)
--   reservation_status: Reserved -> Received (when Paid)
-- The sync daemon must use the service_role key (it bypasses RLS).
-- =============================================================================

begin;

-- 0. Private schema for helpers (not exposed through the Data API) -----------
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated;

-- 1. Link app users to Supabase Auth, drop stored passwords -------------------
alter table public.users add column if not exists auth_id uuid unique references auth.users (id) on delete set null;
update public.users u set auth_id = a.id
  from auth.users a
 where lower(a.email) = lower(u.email) and u.auth_id is null;

do $$
begin
  if exists (select 1 from information_schema.columns
              where table_schema = 'public' and table_name = 'users' and column_name = 'password_hash') then
    execute 'alter table public.users drop column password_hash';
  end if;
end $$;

create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.users
     where auth_id = (select auth.uid()) and role = 'admin'
  );
$$;
revoke all on function private.is_admin() from public;
grant execute on function private.is_admin() to anon, authenticated;

-- Public wrapper so the admin page can ask "am I an admin?".
create or replace function public.is_admin()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$ select private.is_admin(); $$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to authenticated;

-- New sign-ups (email or Google) get a profile row, or claim an existing one by email.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.users set auth_id = new.id
   where lower(email) = lower(new.email) and auth_id is null;
  if not found then
    insert into public.users (auth_id, full_name, email, phone, role, is_email_verified, is_phone_verified, created_at)
    values (
      new.id,
      left(coalesce(nullif(new.raw_user_meta_data ->> 'full_name', ''),
                    nullif(new.raw_user_meta_data ->> 'name', ''),
                    split_part(new.email, '@', 1)), 120),
      lower(new.email),
      coalesce(nullif(left(new.raw_user_meta_data ->> 'phone', 20), ''), 'N/A'),
      'customer', 1, 0, now()
    )
    on conflict (email) do nothing;
  end if;
  return new;
end;
$$;
revoke all on function public.handle_new_auth_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- 2. Reservation columns for ownership and payment verification --------------
alter table public.reservations
  add column if not exists auth_user_id uuid references auth.users (id) on delete set null,
  add column if not exists slip_path text,
  add column if not exists slip_uploaded_at timestamptz,
  add column if not exists payment_note text,
  add column if not exists verified_at timestamptz,
  add column if not exists verified_by uuid references auth.users (id) on delete set null;

update public.reservations r set auth_user_id = a.id
  from auth.users a
 where r.auth_user_id is null and lower(a.email) = lower(r.customer_email);

create index if not exists reservations_auth_user_id_idx on public.reservations (auth_user_id);
create index if not exists reservations_payment_status_idx on public.reservations (payment_status);
create index if not exists reservation_items_reservation_id_idx on public.reservation_items (reservation_id);
create index if not exists payments_reservation_id_idx on public.payments (reservation_id);

-- 3. Checkout: server-side pricing, stock locking, random codes ---------------
-- p_items: [{"id": 1, "qty": 2}, ...]
-- p_slots: {"<bakery_id>": "Today (17:00 - 21:00)", ...}
create or replace function public.place_order(
  p_items jsonb,
  p_slots jsonb,
  p_customer_name text,
  p_customer_phone text,
  p_notes text default null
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
begin
  if v_uid is null or v_email is null then
    raise exception 'Please sign in to place an order.' using errcode = '28000';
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
      'Bank transfer', 'Unpaid', v_notes, (now() at time zone 'UTC'),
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
revoke all on function public.place_order(jsonb, jsonb, text, text, text) from public, anon;
grant execute on function public.place_order(jsonb, jsonb, text, text, text) to authenticated;

-- 4. Payment slip: private bucket + submit + admin review --------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('payment-slips', 'payment-slips', false, 5242880,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "slips: owner uploads to own folder" on storage.objects;
drop policy if exists "slips: owner or admin reads" on storage.objects;
create policy "slips: owner uploads to own folder" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'payment-slips'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
create policy "slips: owner or admin reads" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'payment-slips'
    and ((storage.foldername(name))[1] = (select auth.uid())::text or (select private.is_admin()))
  );
-- No update/delete policies: a slip can't be replaced or removed once uploaded.

create or replace function public.submit_payment_slip(p_code text, p_path text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_res public.reservations%rowtype;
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

  update public.reservations
     set slip_path = p_path, slip_uploaded_at = now(), payment_status = 'Checking', payment_note = null
   where id = v_res.id;

  insert into public.payments (reservation_id, payment_method, gateway_provider, transaction_reference, amount, payment_status, created_at)
  values (v_res.id, 'Bank transfer', 'manual_slip', p_path, v_res.total_amount, 'Checking', now());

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
begin
  if not (select private.is_admin()) then
    raise exception 'Admins only.' using errcode = '42501';
  end if;
  select * into v_res from public.reservations
   where reservation_code = upper(btrim(p_code)) for update;
  if not found then
    raise exception 'Order not found.' using errcode = 'P0002';
  end if;

  if p_action = 'approve' then
    if v_res.payment_status = 'Paid' then return 'Paid'; end if;
    update public.reservations
       set payment_status = 'Paid', reservation_status = 'Received', payment_note = v_note,
           verified_at = now(), verified_by = v_uid
     where id = v_res.id;
    update public.payments set payment_status = 'Paid'
     where reservation_id = v_res.id and payment_status = 'Checking';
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
     where id = v_res.id;
    update public.payments set payment_status = 'Unpaid'
     where reservation_id = v_res.id and payment_status = 'Checking';
    return 'Unpaid';
  end if;
  raise exception 'Unknown action.' using errcode = '22023';
end;
$$;
revoke all on function public.review_payment(text, text, text) from public, anon;
grant execute on function public.review_payment(text, text, text) to authenticated;

-- 5. Public order lookup by code: no email / phone ---------------------------
drop function if exists public.get_reservation_by_code(text);
create function public.get_reservation_by_code(p_code text)
returns table (
  reservation_code text, customer_first_name text, store_name text, bakery_id int,
  pickup_slot text, items_json jsonb, total_amount numeric, payment_method text,
  payment_status text, reservation_status text, payment_note text,
  slip_uploaded boolean, created_at timestamptz, is_mine boolean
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
         case when r.auth_user_id = (select auth.uid()) then r.payment_note end,
         r.slip_path is not null,
         r.created_at at time zone 'UTC',
         r.auth_user_id is not null and r.auth_user_id = (select auth.uid())
    from public.reservations r
   where r.reservation_code = upper(btrim(p_code))
   limit 1;
$$;
revoke all on function public.get_reservation_by_code(text) from public;
grant execute on function public.get_reservation_by_code(text) to anon, authenticated;

-- Signed-in customer's own orders (security invoker: RLS decides what is visible).
create or replace function public.my_orders()
returns table (reservation_code text, store_name text, pickup_slot text, total_amount numeric,
               payment_status text, reservation_status text, payment_note text, created_at timestamptz)
language sql
stable
security invoker
set search_path = ''
as $$
  select r.reservation_code::text, r.store_name, r.pickup_slot, r.total_amount,
         r.payment_status::text, r.reservation_status::text, r.payment_note,
         r.created_at at time zone 'UTC'
    from public.reservations r
   where r.auth_user_id = (select auth.uid())
   order by r.created_at desc
   limit 50;
$$;
revoke all on function public.my_orders() from public, anon;
grant execute on function public.my_orders() to authenticated;

-- 6. Partner leads (contact form) ----------------------------------------------
create table if not exists public.partner_leads (
  id bigint generated always as identity primary key,
  store_name text not null check (char_length(store_name) <= 120),
  district text check (char_length(district) <= 120),
  contact_name text not null check (char_length(contact_name) <= 120),
  phone text not null check (char_length(phone) <= 30),
  email text check (char_length(email) <= 160),
  snack_types text check (char_length(snack_types) <= 400),
  notes text check (char_length(notes) <= 1000),
  created_at timestamptz not null default now()
);

-- 7. Row Level Security on every public table --------------------------------
do $$
declare t text;
begin
  foreach t in array array['bakeries','categories','feedback','food_boxes','guest_customers','payments',
                           'pickup_slots','pilot_surveys','reservation_items','reservations','users',
                           'waitlist','partner_leads'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('drop policy if exists "admin: full access" on public.%I', t);
    execute format('create policy "admin: full access" on public.%I for all to authenticated using ((select private.is_admin())) with check ((select private.is_admin()))', t);
  end loop;
end $$;

-- Catalog: readable by everyone, writable by admins.
grant select on public.bakeries, public.categories, public.food_boxes, public.pickup_slots to anon, authenticated;
grant insert, update, delete on public.bakeries, public.categories, public.food_boxes, public.pickup_slots to authenticated;
drop policy if exists "public: read" on public.bakeries;
drop policy if exists "public: read" on public.categories;
drop policy if exists "public: read" on public.food_boxes;
drop policy if exists "public: read" on public.pickup_slots;
create policy "public: read" on public.bakeries     for select to anon, authenticated using (true);
create policy "public: read" on public.categories   for select to anon, authenticated using (true);
create policy "public: read" on public.food_boxes   for select to anon, authenticated using (true);
create policy "public: read" on public.pickup_slots for select to anon, authenticated using (true);

-- users: customers see their own profile; admins see all.
grant select, insert, update, delete on public.users to authenticated;
drop policy if exists "users: read own" on public.users;
create policy "users: read own" on public.users
  for select to authenticated using (auth_id = (select auth.uid()));

-- reservations / items / payments: owner reads, admin manages; inserts only via place_order().
grant select, insert, update, delete on public.reservations, public.reservation_items, public.payments to authenticated;
drop policy if exists "reservations: read own" on public.reservations;
create policy "reservations: read own" on public.reservations
  for select to authenticated using (auth_user_id = (select auth.uid()));
drop policy if exists "items: read own" on public.reservation_items;
create policy "items: read own" on public.reservation_items
  for select to authenticated
  using (exists (select 1 from public.reservations r
                  where r.id = reservation_id and r.auth_user_id = (select auth.uid())));
drop policy if exists "payments: read own" on public.payments;
create policy "payments: read own" on public.payments
  for select to authenticated
  using (exists (select 1 from public.reservations r
                  where r.id = reservation_id and r.auth_user_id = (select auth.uid())));

-- feedback: published reviews are public; anyone can post a bounded review.
grant select (customer_name, rating, comment, created_at, is_public) on public.feedback to anon, authenticated;
grant insert (customer_name, rating, comment, is_public) on public.feedback to anon, authenticated;
grant select, insert, update, delete on public.feedback to authenticated;
drop policy if exists "feedback: read published" on public.feedback;
drop policy if exists "feedback: post" on public.feedback;
create policy "feedback: read published" on public.feedback
  for select to anon, authenticated using (is_public = 1);
create policy "feedback: post" on public.feedback
  for insert to anon, authenticated
  with check (rating between 1 and 5 and char_length(comment) between 1 and 600
              and char_length(customer_name) between 1 and 160 and is_public = 1);

-- waitlist / partner leads: write-only for the public.
grant insert (email, phone, name, full_name, campus_hub) on public.waitlist to anon, authenticated;
grant select, insert, update, delete on public.waitlist to authenticated;
drop policy if exists "waitlist: join" on public.waitlist;
create policy "waitlist: join" on public.waitlist
  for insert to anon, authenticated
  with check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and char_length(email) <= 160);

grant insert (store_name, district, contact_name, phone, email, snack_types, notes) on public.partner_leads to anon, authenticated;
grant select, insert, update, delete on public.partner_leads to authenticated;
drop policy if exists "partner_leads: submit" on public.partner_leads;
create policy "partner_leads: submit" on public.partner_leads
  for insert to anon, authenticated with check (true);

-- guest_customers / pilot_surveys: admin only (covered by the admin policy above).

-- 8. Catalog: database prices are the source of truth for checkout.
-- Generated from assets/js/data.js by scripts/catalog-to-sql.js. Keep both in sync.
insert into public.food_boxes (id, bakery_id, category_id, name, slug, box_type, condition_grade, price, original_value, expiry_date, description, image_url, available_qty, is_active)
values
  (1, 1, (select id from public.categories where id = 5), 'Fresh Assorted Cakes – 20 Flavors', 'fresh-assorted-cakes-20-flavors', 'near_expiry', 'near_expiry', 69000, 120000, '2027-01-20'::date, 'Mix box of 20 individually sealed soft cakes, sponge rolls, cheese pocket breads, and pastries. Near-expiry clearance deal.', 'assets/img/snacks/fresh_assorted_cakes.jpg', 10, 1),
  (2, 3, (select id from public.categories where id = 2), 'American Chocolate Mix – 500g', 'american-chocolate-mix-500g', 'melted_reset', 'melted_reset', 79000, 300000, '2028-05-25'::date, '500g bag of assorted US fun-size chocolate bars (KitKat, Twix, Milky Way, Almond Joy, Snickers, Reese''s). Softened/melted and re-set.', 'assets/img/snacks/american_chocolate_mix.jpg', 8, 1),
  (3, 2, (select id from public.categories where id = 4), 'Samyang Pretz Sticks', 'samyang-pretz-sticks', 'dented_box', 'dented_box', 25000, 40000, '2027-12-25'::date, 'Glico x Samyang Creamy Buldak Spicy Chicken flavored crispy Pretz biscuit sticks (41g). Outer cardboard box has minor dents.', 'assets/img/snacks/samyang_pretz_sticks.jpg', 12, 1),
  (4, 2, (select id from public.categories where id = 4), 'Japanese Pokémon Gummy Candy Combo', 'japanese-pokemon-gummy-candy-combo', 'near_expiry', 'near_expiry', 20000, 60000, '2026-12-28'::date, 'Combo of 2 Bandai Japan Pokémon Tsuri Gumi fishing gummy candy packs (soda & muscat grape flavor). Near-expiry deal.', 'assets/img/snacks/pokemon_gummy_combo.jpg', 10, 1),
  (5, 1, (select id from public.categories where id = 3), 'Président Cheese – 8 Slices', 'president-cheese-8-slices', 'near_expiry', 'near_expiry', 20000, 60000, '2026-12-22'::date, 'Président French creamy spreadable cheese (8 foil-wrapped portions, 120g) rich in calcium & vitamins A, B2, B12.', 'assets/img/snacks/president_cheese_8.jpg', 9, 1),
  (6, 3, (select id from public.categories where id = 6), 'Vinamilk Sweetened Condensed Milk – 1.284kg', 'vinamilk-sweetened-condensed-milk-1284kg', 'near_expiry', 'near_expiry', 19000, 50000, '2026-12-18'::date, 'Vinamilk Tài Lộc 1.284kg value carton of rich sweetened condensed creamer — ideal for iced milk coffee, smoothies, and desserts.', 'assets/img/snacks/vinamilk_condensed_milk.jpg', 14, 1),
  (7, 2, (select id from public.categories where id = 1), 'Cookies – 400g', 'cookies-400g', 'crumbled_biscuits', 'crumbled_biscuits', 39000, 89000, '2027-05-18'::date, 'Thin & crispy buttery chocolate chip cookies (400g). Cookies broken/crumbled inside the tray during shipping — still super crunchy.', 'assets/img/snacks/cookies_400g.jpg', 7, 1),
  (8, 1, (select id from public.categories where id = 6), 'Thai Bear Brand Milk – 140ml', 'thai-bear-brand-milk-140ml', 'near_expiry', 'near_expiry', 9000, 20000, '2026-12-28'::date, 'Authentic Thai Nestlé Bear Brand High Calcium 100% Sterilized Milk (140ml can). Smooth, creamy taste at over 50% off.', 'assets/img/snacks/thai_bear_brand_milk.jpg', 20, 1),
  (9, 3, (select id from public.categories where id = 2), 'Melting Chocolate Candy – 35g', 'melting-chocolate-candy-35g', 'unsealed_packaging', 'unsealed_packaging', 10000, 30000, '2027-07-21'::date, 'Sedrea cocoa-dusted truffle-shaped melting chocolate candy (35g box). Outer paper flap is unsealed; all individual inner wrappers are sealed.', 'assets/img/snacks/melting_chocolate_candy.jpg', 15, 1)
on conflict (id) do update set bakery_id = excluded.bakery_id, category_id = excluded.category_id, name = excluded.name, slug = excluded.slug,
  box_type = excluded.box_type, condition_grade = excluded.condition_grade, price = excluded.price, original_value = excluded.original_value,
  expiry_date = excluded.expiry_date, description = excluded.description, image_url = excluded.image_url, available_qty = excluded.available_qty, is_active = 1;
update public.food_boxes set is_active = 0 where id not in (1, 2, 3, 4, 5, 6, 7, 8, 9);
select setval(pg_get_serial_sequence('public.food_boxes', 'id'), greatest((select max(id) from public.food_boxes), 1));

commit;
