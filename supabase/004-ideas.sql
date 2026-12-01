-- Idea requests (client -> manufacturer) and suggestions (manufacturer -> client).
-- Run once in SQL Editor if your project was set up before this file existed.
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
