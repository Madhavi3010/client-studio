-- Upload history: remember where each original file is stored and which months it covered.
-- Run once in SQL Editor.
alter table uploads add column if not exists file_path text;
alter table uploads add column if not exists months text;
