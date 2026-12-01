-- NomReNom security lockdown
-- Run once in Supabase → SQL Editor (as the project owner).
--
-- Why: the frontend ships the public anon key (that's normal), but no Row Level
-- Security was enforced, so anyone with that key could read every customer's
-- name, email, phone and PLAINTEXT password, every order, and delete users.
-- After this migration the anon key can only do what the public site needs.
--
-- Before running: make yourself an admin (step 0) or you'll lock yourself out
-- of admin.html. Safe to re-run.

begin;

-- 0. Admin flag ---------------------------------------------------------------
-- public.users.role = 'admin' marks an admin. Promote your own account by email:
--   update public.users set role = 'admin' where email = 'you@example.com';
-- The admin must ALSO exist in Authentication → Users (sign up on register.html).

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.users u
    where lower(u.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
      and u.role = 'admin'
  );
$$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated;

-- 1. Stop storing passwords ----------------------------------------------------
-- Passwords now live only in Supabase Auth (hashed). The old column held them
-- in plaintext. Everyone in it should be treated as compromised.
do $$
begin
  if exists (select 1 from information_schema.columns
             where table_schema = 'public' and table_name = 'users' and column_name = 'password_hash') then
    execute 'alter table public.users alter column password_hash drop not null';
    execute 'update public.users set password_hash = null';
    execute 'alter table public.users drop column password_hash';
  end if;
end $$;

-- Profile rows are created by a trigger when someone signs up via Supabase Auth.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (full_name, email, phone, role, created_at)
  values (
    coalesce(new.raw_user_meta_data ->> 'full_name', split_part(new.email, '@', 1)),
    lower(new.email),
    nullif(new.raw_user_meta_data ->> 'phone', ''),
    'customer',
    now()
  )
  on conflict do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- 2. users: private ------------------------------------------------------------
alter table public.users enable row level security;
alter table public.users force row level security;
drop policy if exists users_self_read on public.users;
drop policy if exists users_admin_all on public.users;
create policy users_self_read on public.users
  for select to authenticated
  using (lower(email) = lower(auth.jwt() ->> 'email'));
create policy users_admin_all on public.users
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
-- Lock down columns a customer could otherwise flip (e.g. role).
revoke insert, update, delete on public.users from anon, authenticated;
grant select on public.users to authenticated;

-- 3. reservations: signed-in customers place and read their OWN orders --------
-- Checkout requires an account. Guests cannot insert, and nobody can list
-- other people's orders.
alter table public.reservations enable row level security;
alter table public.reservations force row level security;
drop policy if exists reservations_insert on public.reservations;
drop policy if exists reservations_own_insert on public.reservations;
drop policy if exists reservations_own_read on public.reservations;
drop policy if exists reservations_admin_all on public.reservations;
create policy reservations_own_insert on public.reservations
  for insert to authenticated
  with check (
    lower(customer_email) = lower(auth.jwt() ->> 'email')
    and reservation_status = 'Reserved'
    and coalesce(payment_status, 'Unpaid') = 'Unpaid'
    and total_amount >= 0
  );
create policy reservations_own_read on public.reservations
  for select to authenticated
  using (lower(customer_email) = lower(auth.jwt() ->> 'email'));
create policy reservations_admin_all on public.reservations
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
revoke insert, select, update, delete on public.reservations from anon;
grant insert, select on public.reservations to authenticated;

-- Order lookup for track.html: needs the code AND the email used at checkout,
-- returns one order, no enumeration.
create or replace function public.get_reservation(p_code text, p_email text)
returns table (
  reservation_code text, customer_name text, store_name text, bakery_id int,
  pickup_slot text, items_json jsonb, total_amount numeric,
  payment_method text, reservation_status text, created_at timestamptz
)
language sql
stable
security definer
set search_path = public
as $$
  select r.reservation_code::text, r.customer_name::text, r.store_name::text, r.bakery_id::int,
         r.pickup_slot::text, to_jsonb(r.items_json), r.total_amount::numeric,
         r.payment_method::text, r.reservation_status::text, r.created_at::timestamptz
  from public.reservations r
  where upper(r.reservation_code) = upper(trim(p_code))
    and lower(r.customer_email) = lower(trim(p_email))
  limit 1;
$$;
revoke all on function public.get_reservation(text, text) from public;
grant execute on function public.get_reservation(text, text) to anon, authenticated;

-- 4. waitlist: write-only for the public ---------------------------------------
alter table public.waitlist enable row level security;
alter table public.waitlist force row level security;
drop policy if exists waitlist_insert on public.waitlist;
drop policy if exists waitlist_admin_all on public.waitlist;
create policy waitlist_insert on public.waitlist
  for insert to anon, authenticated
  with check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$');
create policy waitlist_admin_all on public.waitlist
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
revoke select, update, delete on public.waitlist from anon;
grant insert on public.waitlist to anon, authenticated;

-- 5. feedback: public can read published reviews and post new ones ------------
alter table public.feedback enable row level security;
alter table public.feedback force row level security;
drop policy if exists feedback_public_read on public.feedback;
drop policy if exists feedback_insert on public.feedback;
drop policy if exists feedback_admin_all on public.feedback;
create policy feedback_public_read on public.feedback
  for select to anon, authenticated
  using (coalesce(is_public::text, '') in ('1', 'true', 't'));
create policy feedback_insert on public.feedback
  for insert to anon, authenticated
  with check (rating between 1 and 5 and char_length(coalesce(comment, '')) <= 600);
create policy feedback_admin_all on public.feedback
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
revoke update, delete on public.feedback from anon;
grant select, insert on public.feedback to anon, authenticated;

-- 6. partner_leads: store sign-ups from contact.html ---------------------------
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
alter table public.partner_leads enable row level security;
alter table public.partner_leads force row level security;
drop policy if exists partner_leads_insert on public.partner_leads;
drop policy if exists partner_leads_admin_all on public.partner_leads;
create policy partner_leads_insert on public.partner_leads
  for insert to anon, authenticated with check (true);
create policy partner_leads_admin_all on public.partner_leads
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
grant insert on public.partner_leads to anon, authenticated;

-- 7. food_boxes (catalog) is public read-only ------------------------------------
do $$
begin
  if to_regclass('public.food_boxes') is not null then
    execute 'alter table public.food_boxes enable row level security';
    execute 'drop policy if exists food_boxes_public_read on public.food_boxes';
    execute 'create policy food_boxes_public_read on public.food_boxes for select to anon, authenticated using (true)';
    execute 'revoke insert, update, delete on public.food_boxes from anon';
  end if;
end $$;

commit;

-- After running:
--  * Rotate nothing in the frontend — the anon key is meant to be public.
--  * The Google Sheets sync scripts now need the service_role key from an
--    environment variable (see sync_*.ps1). Never commit that key.
--  * In Authentication → Providers → Email, keep "Confirm email" ON.
--  * Ask existing users to reset their password: their old ones were readable.
