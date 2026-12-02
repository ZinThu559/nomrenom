-- Order lookup: for the owner, each store order in the checkout also carries its pickup PIN,
-- items and store id, so the order page can show every store pickup.
begin;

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
                                   'code', g.reservation_code, 'store', g.store_name, 'bakery_id', g.bakery_id,
                                   'slot', g.pickup_slot, 'total', g.total_amount, 'payment_status', g.payment_status::text,
                                   'status', g.reservation_status, 'pin', g.pickup_pin, 'items', g.items_json,
                                   'method', g.payment_method) order by g.bakery_id)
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
