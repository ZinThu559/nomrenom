-- Customers can cancel their own order while it is still safe to do so:
-- unpaid, no slip uploaded, not yet ready for pickup. Bank-transfer orders are cancelled for
-- the whole checkout (one payment); cash-on-pickup orders per store. Stock is put back.
begin;

create or replace function public.customer_cancel_order(p_code text, p_reason text)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_res public.reservations%rowtype;
  v_reason text := nullif(left(btrim(coalesce(p_reason, '')), 200), '');
  v_ids int[];
begin
  if v_uid is null then
    raise exception 'Please sign in.' using errcode = '28000';
  end if;
  if v_reason is null then
    raise exception 'Please choose a reason.' using errcode = '22023';
  end if;
  select * into v_res from public.reservations
   where reservation_code = upper(btrim(p_code)) and auth_user_id = v_uid
   for update;
  if not found then
    raise exception 'Order not found.' using errcode = 'P0002';
  end if;
  if v_res.reservation_status = 'Cancelled' then
    return 0;
  end if;
  if v_res.payment_status <> 'Unpaid' or v_res.slip_path is not null and v_res.payment_note is null then
    raise exception 'This order can''t be cancelled online because a payment is being checked or was received. Please contact the store.' using errcode = 'P0001';
  end if;
  if v_res.reservation_status in ('Ready for pickup', 'Picked up') then
    raise exception 'The store has already prepared this order. Please contact the store.' using errcode = 'P0001';
  end if;

  if v_res.payment_method = 'Cash on pickup' then
    v_ids := array[v_res.id];
  else
    select array_agg(g.id) into v_ids from private.payment_group(v_res.id) g
     where g.payment_status = 'Unpaid' and coalesce(g.reservation_status, '') not in ('Cancelled', 'Ready for pickup', 'Picked up');
  end if;

  update public.food_boxes f set available_qty = f.available_qty + x.qty
    from (select i.food_box_id, sum(i.quantity) as qty from public.reservation_items i
           where i.reservation_id = any (v_ids) group by 1) x
   where f.id = x.food_box_id;

  update public.reservations
     set reservation_status = 'Cancelled', payment_note = 'Cancelled by customer: ' || v_reason
   where id = any (v_ids);

  return coalesce(array_length(v_ids, 1), 0);
end;
$$;
revoke all on function public.customer_cancel_order(text, text) from public, anon;
grant execute on function public.customer_cancel_order(text, text) to authenticated;

commit;
