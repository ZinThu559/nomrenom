-- Admin-editable settings (e.g. the Google Sheet used for operations).
-- Readable and writable by admins only.
begin;

create table if not exists public.app_settings (
  key text primary key check (char_length(key) <= 60),
  value jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);

alter table public.app_settings enable row level security;
revoke all on public.app_settings from anon, authenticated;
grant select, insert, update on public.app_settings to authenticated;

drop policy if exists "admin: full access" on public.app_settings;
create policy "admin: full access" on public.app_settings
  for all to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));

create or replace function private.touch_app_settings()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  new.updated_by := (select auth.uid());
  return new;
end; $$;
drop trigger if exists app_settings_touch on public.app_settings;
create trigger app_settings_touch before insert or update on public.app_settings
  for each row execute function private.touch_app_settings();

-- Seed with the sheet the operations team already uses.
insert into public.app_settings (key, value) values ('google_sheet', jsonb_build_object(
  'url', 'https://docs.google.com/spreadsheets/d/15pd5IJjncirt95cPLFLeN0T7a8sAl2jDhW7EpeCPMyM/edit',
  'tabs', jsonb_build_array(
    jsonb_build_object('label', 'Orders', 'gid', '1628576689'),
    jsonb_build_object('label', 'Waitlist', 'gid', '361628714'),
    jsonb_build_object('label', 'Customers', 'gid', '0'),
    jsonb_build_object('label', 'Feedback', 'gid', '2047902884')
  )
))
on conflict (key) do nothing;

commit;
