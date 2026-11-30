-- MariluStudio: история клиентов из YClients (визиты, сумма, первый/последний визит, скидка)
-- Выполнить один раз в Supabase → SQL Editor (после 005_schedule.sql)
alter table public.clients add column if not exists email text;
alter table public.clients add column if not exists discount numeric not null default 0;
alter table public.clients add column if not exists hist_visits int not null default 0;   -- визиты до перехода в MariluStudio
alter table public.clients add column if not exists hist_spent numeric not null default 0; -- потратил до перехода
alter table public.clients add column if not exists first_visit date;
alter table public.clients add column if not exists last_visit date;
create index if not exists clients_studio_phone_idx on public.clients(studio_id, phone);
