-- Give a login access. First create the user in Supabase:
--   Authentication -> Users -> Add user -> Create new user (email + password, tick "Auto confirm").
-- Then run ONE of these in SQL Editor (change the email):

-- Client login (sees only their company; t1 = Aroma Retail, t2 = Zenith Brands, t3 = Nova Scents)
insert into profiles (user_id, role, client_id, full_name)
select id, 'client', 't1', 'Aroma Retail user' from auth.users where email = 'client1@example.com';

-- Manufacturer login (sees everything)
insert into profiles (user_id, role, client_id, full_name)
select id, 'manufacturer', null, 'Manufacturer admin' from auth.users where email = 'admin@example.com';
