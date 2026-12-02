-- public.orders is a convenience view over reservations. Views run with the
-- creator's rights by default, which bypassed RLS and let the public key read
-- and modify every order through /rest/v1/orders. Make it respect RLS and
-- restrict it to signed-in users (customers see their own rows, admins all).
alter view public.orders set (security_invoker = true);
revoke all on public.orders from anon, authenticated;
grant select on public.orders to authenticated;

-- Trigger functions must not be callable as RPC endpoints.
revoke execute on function public.auto_link_reservation_user_id() from public, anon, authenticated;
revoke execute on function public.handle_new_auth_user() from public, anon, authenticated;
