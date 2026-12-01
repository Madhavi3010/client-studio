-- Client Studio database schema (Supabase / PostgreSQL)
-- Run once in Supabase: SQL Editor -> New query -> paste -> Run.
-- Then run seed.sql for the sample data.

-- ============ Reference data (shared, read-only for users) ============
create table families (
  id     smallint primary key,
  name   text not null unique,
  color  text not null
);

create table notes (
  name       text primary key,
  family_id  smallint not null references families(id),
  layer      char(1) not null check (layer in ('t','h','b')),  -- top / heart / base
  warmth     numeric(3,2) not null check (warmth between 0 and 1),
  intensity  numeric(3,2) not null check (intensity between 0 and 1)
);

create table cities (
  id       smallint primary key,
  name     text not null unique,
  country  text
);

-- Benchmark demand share per city per family (sample data, not real market data)
create table market_demand (
  city_id    smallint references cities(id),
  family_id  smallint references families(id),
  share      numeric(4,3) not null,
  primary key (city_id, family_id)
);

-- ============ Tenants and users ============
create table clients (
  id              text primary key,             -- e.g. 't1'
  name            text not null,
  share_insights  boolean not null default false, -- may appear (anonymised) in manufacturer insights
  created_at      timestamptz not null default now()
);

-- One row per login. role = 'client' (must have client_id) or 'manufacturer'.
create table profiles (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  role       text not null check (role in ('client','manufacturer')),
  client_id  text references clients(id),
  full_name  text,
  check (role = 'manufacturer' or client_id is not null)
);

-- ============ Client data ============
create table perfumes (
  id          text primary key,                 -- e.g. 'A-101'
  client_id   text not null references clients(id),
  name        text not null,
  created_at  timestamptz not null default now(),
  unique (client_id, name)
);

create table perfume_notes (
  perfume_id  text references perfumes(id) on delete cascade,
  note        text references notes(name),
  layer       char(1) not null check (layer in ('t','h','b')),
  position    smallint not null default 0,
  primary key (perfume_id, note, layer)
);

create table uploads (
  id           bigint generated always as identity primary key,
  client_id    text not null references clients(id),
  uploaded_by  uuid references auth.users(id) default auth.uid(),
  file_name    text,
  row_count    int,
  skipped      int default 0,
  created_at   timestamptz not null default now()
);

create table sales (
  id          bigint generated always as identity primary key,
  client_id   text not null references clients(id),
  perfume_id  text not null references perfumes(id) on delete cascade,
  city_id     smallint not null references cities(id),
  month       date not null default date_trunc('month', now())::date,  -- first day of month
  units       int not null check (units >= 0),
  upload_id   bigint references uploads(id) on delete set null,
  unique (perfume_id, city_id, month)          -- re-uploading a month replaces it
);
create index sales_client_month on sales (client_id, month);

-- ============ Helpers for the security rules ============
create or replace function public.is_manufacturer() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where user_id = auth.uid() and role = 'manufacturer')
$$;

create or replace function public.my_client() returns text
language sql stable security definer set search_path = public as $$
  select client_id from profiles where user_id = auth.uid()
$$;

-- A sale's client must match its perfume's client
create or replace function public.sales_client_check() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.client_id is distinct from (select client_id from perfumes where id = new.perfume_id) then
    raise exception 'Perfume % does not belong to client %', new.perfume_id, new.client_id;
  end if;
  return new;
end $$;
create trigger sales_client_check before insert or update on sales
  for each row execute function public.sales_client_check();

-- ============ Row Level Security ============
alter table families      enable row level security;
alter table notes         enable row level security;
alter table cities        enable row level security;
alter table market_demand enable row level security;
alter table clients       enable row level security;
alter table profiles      enable row level security;
alter table perfumes      enable row level security;
alter table perfume_notes enable row level security;
alter table uploads       enable row level security;
alter table sales         enable row level security;

-- Reference data: any logged-in user reads; only manufacturer writes
create policy ref_read on families      for select to authenticated using (true);
create policy ref_read on notes         for select to authenticated using (true);
create policy ref_read on cities        for select to authenticated using (true);
create policy ref_read on market_demand for select to authenticated using (true);
create policy ref_write on families      for all to authenticated using (is_manufacturer()) with check (is_manufacturer());
create policy ref_write on notes         for all to authenticated using (is_manufacturer()) with check (is_manufacturer());
create policy ref_write on cities        for all to authenticated using (is_manufacturer()) with check (is_manufacturer());
create policy ref_write on market_demand for all to authenticated using (is_manufacturer()) with check (is_manufacturer());

-- Clients: see own company; manufacturer sees and manages all
create policy clients_read  on clients for select to authenticated using (id = my_client() or is_manufacturer());
create policy clients_write on clients for all    to authenticated using (is_manufacturer()) with check (is_manufacturer());

-- Profiles: see own; manufacturer manages all
create policy profiles_read  on profiles for select to authenticated using (user_id = auth.uid() or is_manufacturer());
create policy profiles_write on profiles for all    to authenticated using (is_manufacturer()) with check (is_manufacturer());

-- Perfumes and their notes: own client or manufacturer
create policy perfumes_all on perfumes for all to authenticated
  using (client_id = my_client() or is_manufacturer())
  with check (client_id = my_client() or is_manufacturer());
create policy perfume_notes_all on perfume_notes for all to authenticated
  using (exists (select 1 from perfumes p where p.id = perfume_id and (p.client_id = my_client() or is_manufacturer())))
  with check (exists (select 1 from perfumes p where p.id = perfume_id and (p.client_id = my_client() or is_manufacturer())));

-- Uploads and sales: own client or manufacturer
create policy uploads_all on uploads for all to authenticated
  using (client_id = my_client() or is_manufacturer())
  with check (client_id = my_client() or is_manufacturer());
create policy sales_all on sales for all to authenticated
  using (client_id = my_client() or is_manufacturer())
  with check (client_id = my_client() or is_manufacturer());

-- ============ Storage bucket for original upload files ============
-- Files are stored as <client_id>/<timestamp>-<filename>
insert into storage.buckets (id, name, public) values ('uploads', 'uploads', false)
  on conflict (id) do nothing;
create policy upload_files_rw on storage.objects for all to authenticated
  using (bucket_id = 'uploads' and ((storage.foldername(name))[1] = my_client() or is_manufacturer()))
  with check (bucket_id = 'uploads' and ((storage.foldername(name))[1] = my_client() or is_manufacturer()));

-- ============ Client can turn "share anonymised totals" on or off ============
create or replace function public.set_share(on_off boolean) returns void
language sql security definer set search_path = public as $$
  update clients set share_insights = on_off where id = my_client()
$$;
grant execute on function public.set_share(boolean) to authenticated;

-- ============ Let logged-in users use the tables (rows are still limited by the rules above) ============
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant execute on all functions in schema public to authenticated;

-- ============ Ideas (same as 004-ideas.sql) ============
create table if not exists ideas (
  id          bigint generated always as identity primary key,
  client_id   text not null references clients(id) on delete cascade,
  kind        text not null check (kind in ('request','suggestion')),
  concept     jsonb not null check (jsonb_typeof(concept) = 'object' and pg_column_size(concept) < 8192),
  status      text not null default 'new' check (status in ('new','in_progress','done','declined')),
  created_by  uuid references auth.users(id) on delete set null default auth.uid(),
  created_at  timestamptz not null default now()
);
create index if not exists ideas_client on ideas (client_id, created_at desc);
alter table ideas enable row level security;

drop policy if exists ideas_read on ideas;
drop policy if exists ideas_client_request on ideas;
drop policy if exists ideas_manufacturer on ideas;
-- Clients see their own company's ideas; manufacturer sees all
create policy ideas_read on ideas for select to authenticated
  using (client_id = my_client() or is_manufacturer());
-- Clients can only create new requests for their own company
create policy ideas_client_request on ideas for insert to authenticated
  with check (kind = 'request' and client_id = my_client() and status = 'new' and created_by = auth.uid());
-- Manufacturer can send suggestions, change status and delete
create policy ideas_manufacturer on ideas for all to authenticated
  using (is_manufacturer()) with check (is_manufacturer());

grant select, insert, update, delete on ideas to authenticated;

-- ============ Admin page (same as 005-admin.sql) ============
-- List every login with its access
create or replace function public.admin_users()
returns table (user_id uuid, email text, role text, client_id text, last_sign_in timestamptz, created_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_manufacturer() then raise exception 'Only the manufacturer can see logins'; end if;
  return query
    select u.id, u.email::text, p.role, p.client_id, u.last_sign_in_at, u.created_at
    from auth.users u left join profiles p on p.user_id = u.id
    order by u.created_at;
end $$;

-- Give a login access: p_role = 'client' (with p_client), 'manufacturer', or 'none' to remove access
create or replace function public.admin_set_access(p_user uuid, p_role text, p_client text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_manufacturer() then raise exception 'Only the manufacturer can change access'; end if;
  if p_user = auth.uid() and p_role <> 'manufacturer' then raise exception 'You cannot remove your own manufacturer access'; end if;
  if not exists (select 1 from auth.users where id = p_user) then raise exception 'Login not found'; end if;
  if p_role = 'none' then
    delete from profiles where user_id = p_user;
  elsif p_role = 'manufacturer' then
    insert into profiles (user_id, role, client_id) values (p_user, 'manufacturer', null)
      on conflict (user_id) do update set role = 'manufacturer', client_id = null;
  elsif p_role = 'client' then
    if not exists (select 1 from clients where id = p_client) then raise exception 'Client not found'; end if;
    insert into profiles (user_id, role, client_id) values (p_user, 'client', p_client)
      on conflict (user_id) do update set role = 'client', client_id = p_client;
  else
    raise exception 'Unknown access type %', p_role;
  end if;
end $$;

-- Create or update a perfume and its notes in one step
create or replace function public.admin_save_perfume(p_new boolean, p_id text, p_client text, p_name text,
  p_top text[], p_heart text[], p_base text[])
returns void language plpgsql security invoker set search_path = public as $$
begin
  if not is_manufacturer() then raise exception 'Only the manufacturer can edit perfumes'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'Perfume name is required'; end if;
  if p_id !~ '^[A-Za-z0-9_-]{1,20}$' then raise exception 'Perfume ID may use letters, numbers, - and _ (max 20)'; end if;
  if coalesce(cardinality(p_top), 0) + coalesce(cardinality(p_heart), 0) + coalesce(cardinality(p_base), 0) = 0 then
    raise exception 'Pick at least one note'; end if;
  if p_new then
    if exists (select 1 from perfumes where id = p_id) then raise exception 'Perfume ID % is already used', p_id; end if;
    insert into perfumes (id, client_id, name) values (p_id, p_client, trim(p_name));
  else
    update perfumes set name = trim(p_name) where id = p_id and client_id = p_client;
    if not found then raise exception 'Perfume % not found for this client', p_id; end if;
  end if;
  delete from perfume_notes where perfume_id = p_id;
  insert into perfume_notes (perfume_id, note, layer, position)
    select p_id, n, 't', o - 1 from unnest(coalesce(p_top,   '{}')) with ordinality as x(n, o)
    union all select p_id, n, 'h', o - 1 from unnest(coalesce(p_heart, '{}')) with ordinality as x(n, o)
    union all select p_id, n, 'b', o - 1 from unnest(coalesce(p_base,  '{}')) with ordinality as x(n, o);
end $$;

revoke execute on function public.admin_users() from public, anon;
revoke execute on function public.admin_set_access(uuid, text, text) from public, anon;
revoke execute on function public.admin_save_perfume(boolean, text, text, text, text[], text[], text[]) from public, anon;
grant execute on function public.admin_users() to authenticated;
grant execute on function public.admin_set_access(uuid, text, text) to authenticated;
grant execute on function public.admin_save_perfume(boolean, text, text, text, text[], text[], text[]) to authenticated;

-- ============ Upload history (same as 006-upload-history.sql) ============
alter table uploads add column if not exists file_path text;
alter table uploads add column if not exists months text;

-- ============ App settings (same as 007-demand-source.sql) ============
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
