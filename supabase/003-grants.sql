-- Run once if login says "permission denied for table ...".

-- ============ Let logged-in users use the tables (rows are still limited by the rules above) ============
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant execute on all functions in schema public to authenticated;
