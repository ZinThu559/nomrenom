-- Real-world counter pickup:
--   * every order gets a private 4-digit pickup PIN, shown only to its owner;
--   * staff mark an order "Ready for pickup" once it is bagged (bank transfer must be Paid);
--   * staff release it with mark_picked_up(code, pin): the PIN the customer gives must match.
--     Cash-on-pickup orders are marked paid at the same time.
begin;

alter table public.reservations
  add column if not exists pickup_pin text,
  add column if not exists ready_at timestamptz;

create or replace function private.set_pickup_pin()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.pickup_pin is null then
    new.pickup_pin := lpad((floor(random() * 10000))::int::text, 4, '0');
  end if;
  return new;
end; $$;
drop trigger if exists reservations_set_pickup_pin on public.reservations;
create trigger reservations_set_pickup_pin before insert on public.reservations
  for each row execute function private.set_pickup_pin();

update public.reservations set pickup_pin = lpad((floor(random() * 10000))::int::text, 4, '0')
 where pickup_pin is null;

create or replace function public.mark_ready(p_code text)
returns text language plpgsql security definer set search_path = '' as $$
declare
  v_res public.reservations%rowtype;
begin
  if not (select private.is_admin()) then
    raise exception 'Admins only.' using errcode = '42501';
  end if;
  select * into v_res from public.reservations where reservation_code = upper(btrim(p_code)) for update;
  if not found then
    raise exception 'No order with code %.', upper(btrim(p_code)) using errcode = 'P0002';
  end if;
  if v_res.reservation_status in ('Cancelled', 'Picked up') then
    raise exception 'This order is already %.', lower(v_res.reservation_status) using errcode = 'P0001';
  end if;
  if v_res.payment_method <> 'Cash on pickup' and v_res.payment_status <> 'Paid' then
    raise exception 'Payment for % is not verified yet. Approve the slip first.', v_res.reservation_code using errcode = 'P0001';
  end if;
  update public.reservations set reservation_status = 'Ready for pickup', ready_at = now() where id = v_res.id;
  return 'Ready for pickup';
end; $$;
revoke all on function public.mark_ready(text) from public, anon;
grant execute on function public.mark_ready(text) to authenticated;

drop function if exists public.mark_picked_up(text);
create function public.mark_picked_up(p_code text, p_pin text)
returns text language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := (select auth.uid());
  v_res public.reservations%rowtype;
begin
  if not (select private.is_admin()) then
    raise exception 'Admins only.' using errcode = '42501';
  end if;
  select * into v_res from public.reservations where reservation_code = upper(btrim(p_code)) for update;
  if not found then
    raise exception 'No order with code %.', upper(btrim(p_code)) using errcode = 'P0002';
  end if;
  if v_res.reservation_status = 'Cancelled' then
    raise exception 'This order was cancelled.' using errcode = 'P0001';
  end if;
  if v_res.reservation_status = 'Picked up' then
    return 'Picked up';
  end if;
  if v_res.payment_method <> 'Cash on pickup' and v_res.payment_status <> 'Paid' then
    raise exception 'Payment for % is not verified yet. Approve the slip first.', v_res.reservation_code using errcode = 'P0001';
  end if;
  if v_res.pickup_pin is null or btrim(coalesce(p_pin, '')) <> v_res.pickup_pin then
    raise exception 'PIN does not match. Ask the customer to check the PIN on their order page.' using errcode = 'P0001';
  end if;
  update public.reservations
     set reservation_status = 'Picked up', picked_up_at = now(), picked_up_by = v_uid,
         payment_status = 'Paid',
         verified_at = coalesce(verified_at, now()), verified_by = coalesce(verified_by, v_uid)
   where id = v_res.id;
  return 'Picked up';
end; $$;
revoke all on function public.mark_picked_up(text, text) from public, anon;
grant execute on function public.mark_picked_up(text, text) to authenticated;

drop function if exists public.get_reservation_by_code(text);
create function public.get_reservation_by_code(p_code text)
returns table (
  reservation_code text, customer_first_name text, store_name text, bakery_id int,
  pickup_slot text, items_json jsonb, total_amount numeric, payment_method text,
  payment_status text, reservation_status text, payment_note text,
  slip_uploaded boolean, created_at timestamptz, is_mine boolean, has_review boolean,
  checkout_ref text, payment_total numeric, payment_orders jsonb, pickup_pin text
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
                                  from private.payment_group(r.id) g) end,
         case when m.mine then r.pickup_pin end
    from public.reservations r
    cross join lateral (select r.auth_user_id is not null and r.auth_user_id = (select auth.uid()) as mine) m
   where r.reservation_code = upper(btrim(p_code))
   limit 1;
$$;
revoke all on function public.get_reservation_by_code(text) from public;
grant execute on function public.get_reservation_by_code(text) to anon, authenticated;

commit;
