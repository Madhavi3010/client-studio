-- App settings (e.g. where the market demand figures come from). Run once in SQL Editor.
create table if not exists app_settings (
  key         text primary key,
  value       text not null,
  updated_at  timestamptz not null default now()
);
alter table app_settings enable row level security;
drop policy if exists settings_read on app_settings;
drop policy if exists settings_write on app_settings;
create policy settings_read  on app_settings for select to authenticated using (true);
create policy settings_write on app_settings for all to authenticated using (is_manufacturer()) with check (is_manufacturer());
grant select, insert, update, delete on app_settings to authenticated;
