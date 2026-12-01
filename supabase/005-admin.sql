-- Admin page functions (manufacturer only). Run once in SQL Editor.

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
