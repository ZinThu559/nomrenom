-- Counter pickup handling by staff.
--   mark_picked_up(code): bank transfer orders must already be Paid; cash-on-pickup orders are
--   marked cash collected (Paid) and picked up in one step. Sets reservation_status 'Picked up'.
--   cancel_order(code, reason): unpaid no-shows -> 'Cancelled' and their stock is put back.
begin;

alter table public.reservations
  add column if not exists picked_up_at timestamptz,
  add column if not exists picked_up_by uuid references auth.users (id) on delete set null;

create or replace function public.mark_picked_up(p_code text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_res public.reservations%rowtype;
begin
  if not (select private.is_admin()) then
    raise exception 'Admins only.' using errcode = '42501';
  end if;
  select * into v_res from public.reservations
   where reservation_code = upper(btrim(p_code)) for update;
  if not found then
    raise exception 'No order with code %.', upper(btrim(p_code)) using errcode = 'P0002';
  end if;
  if coalesce(v_res.reservation_status, '') = 'Cancelled' then
    raise exception 'This order was cancelled.' using errcode = 'P0001';
  end if;
  if v_res.reservation_status = 'Picked up' then
    return 'Picked up';
  end if;

  if v_res.payment_method = 'Cash on pickup' then
    update public.reservations
       set payment_status = 'Paid', reservation_status = 'Picked up',
           verified_at = coalesce(verified_at, now()), verified_by = coalesce(verified_by, v_uid),
           picked_up_at = now(), picked_up_by = v_uid
     where id = v_res.id;
  else
    if v_res.payment_status <> 'Paid' then
      raise exception 'Payment for % is not verified yet. Approve the slip first.', v_res.reservation_code using errcode = 'P0001';
    end if;
    update public.reservations
       set reservation_status = 'Picked up', picked_up_at = now(), picked_up_by = v_uid
     where id = v_res.id;
  end if;
  return 'Picked up';
end;
$$;
revoke all on function public.mark_picked_up(text) from public, anon;
grant execute on function public.mark_picked_up(text) to authenticated;

create or replace function public.cancel_order(p_code text, p_reason text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_res public.reservations%rowtype;
begin
  if not (select private.is_admin()) then
    raise exception 'Admins only.' using errcode = '42501';
  end if;
  select * into v_res from public.reservations
   where reservation_code = upper(btrim(p_code)) for update;
  if not found then
    raise exception 'No order with code %.', upper(btrim(p_code)) using errcode = 'P0002';
  end if;
  if v_res.payment_status = 'Paid' then
    raise exception 'Paid orders can''t be cancelled here. Refund the customer first.' using errcode = 'P0001';
  end if;
  if coalesce(v_res.reservation_status, '') = 'Cancelled' then
    return 'Cancelled';
  end if;

  update public.food_boxes f set available_qty = f.available_qty + i.quantity
    from public.reservation_items i
   where i.reservation_id = v_res.id and f.id = i.food_box_id;

  update public.reservations
     set reservation_status = 'Cancelled', payment_status = 'Unpaid',
         payment_note = coalesce(nullif(left(btrim(coalesce(p_reason, '')), 300), ''), 'Cancelled by staff'),
         verified_at = now(), verified_by = v_uid
   where id = v_res.id;
  return 'Cancelled';
end;
$$;
revoke all on function public.cancel_order(text, text) from public, anon;
grant execute on function public.cancel_order(text, text) to authenticated;

commit;
