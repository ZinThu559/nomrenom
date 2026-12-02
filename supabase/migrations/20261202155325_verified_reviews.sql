-- Verified reviews: only the customer who picked up a paid order can review it, once.
-- Reviews are read through public_reviews(), which exposes no contact details.
begin;

create unique index if not exists feedback_one_per_order on public.feedback (reservation_id) where reservation_id is not null;

-- New reviews must come from a real order (no anonymous posting).
drop policy if exists "feedback: post" on public.feedback;
revoke insert on public.feedback from anon;
revoke insert (customer_name, rating, comment, is_public) on public.feedback from anon, authenticated;

create or replace function public.submit_order_review(p_code text, p_rating int, p_comment text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_res public.reservations%rowtype;
  v_comment text := btrim(coalesce(p_comment, ''));
  v_first text;
  v_box int;
begin
  if v_uid is null then
    raise exception 'Please sign in to leave a review.' using errcode = '28000';
  end if;
  if p_rating is null or p_rating not between 1 and 5 then
    raise exception 'Please choose a rating from 1 to 5.' using errcode = '22023';
  end if;
  if char_length(v_comment) not between 10 and 600 then
    raise exception 'Please write at least a sentence (10–600 characters).' using errcode = '22023';
  end if;
  select * into v_res from public.reservations
   where reservation_code = upper(btrim(p_code)) and auth_user_id = v_uid;
  if not found then
    raise exception 'Order not found.' using errcode = 'P0002';
  end if;
  if v_res.payment_status <> 'Paid' then
    raise exception 'You can review an order once it has been paid and picked up.' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.feedback f where f.reservation_id = v_res.id) then
    raise exception 'You already reviewed this order. Thank you!' using errcode = 'P0001';
  end if;

  v_first := nullif(split_part(btrim(coalesce(v_res.customer_name, '')), ' ', 1), '');
  select (v_res.items_json -> 0 ->> 'id')::int into v_box;

  insert into public.feedback (reservation_id, user_id, food_box_id, customer_name, rating, comment, is_public, created_at)
  values (v_res.id, v_res.user_id,
          (select f.id from public.food_boxes f where f.id = v_box),
          coalesce(v_first, 'Student'), p_rating, v_comment, 1, now() at time zone 'UTC');
  return 'ok';
end;
$$;
revoke all on function public.submit_order_review(text, int, text) from public, anon;
grant execute on function public.submit_order_review(text, int, text) to authenticated;

-- Public read model: first name, rating, text, date, verified flag, snack and store.
create or replace function public.public_reviews()
returns table (customer_name text, rating int, comment text, created_at timestamptz,
               verified boolean, snack_name text, store_name text)
language sql
stable
security definer
set search_path = ''
as $$
  select split_part(btrim(coalesce(f.customer_name, 'Student')), ' (', 1),
         f.rating, f.comment,
         f.created_at at time zone 'UTC',
         f.reservation_id is not null,
         b.name,
         r.store_name
    from public.feedback f
    left join public.reservations r on r.id = f.reservation_id
    left join public.food_boxes b on b.id = f.food_box_id
   where f.is_public = 1
   order by f.created_at desc
   limit 200;
$$;
revoke all on function public.public_reviews() from public;
grant execute on function public.public_reviews() to anon, authenticated;

-- Order lookup also reports whether the order already has a review.
drop function if exists public.get_reservation_by_code(text);
create function public.get_reservation_by_code(p_code text)
returns table (
  reservation_code text, customer_first_name text, store_name text, bakery_id int,
  pickup_slot text, items_json jsonb, total_amount numeric, payment_method text,
  payment_status text, reservation_status text, payment_note text,
  slip_uploaded boolean, created_at timestamptz, is_mine boolean, has_review boolean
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
         r.auth_user_id is not null and r.auth_user_id = (select auth.uid()),
         exists (select 1 from public.feedback f where f.reservation_id = r.id)
    from public.reservations r
   where r.reservation_code = upper(btrim(p_code))
   limit 1;
$$;
revoke all on function public.get_reservation_by_code(text) from public;
grant execute on function public.get_reservation_by_code(text) to anon, authenticated;

commit;
