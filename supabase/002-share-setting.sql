-- Run once if you already ran schema.sql before 2026-12-01.
-- Lets a client turn "Share anonymised totals with my manufacturer" on or off.
create or replace function public.set_share(on_off boolean) returns void
language sql security definer set search_path = public as $$
  update clients set share_insights = on_off where id = my_client()
$$;
grant execute on function public.set_share(boolean) to authenticated;
