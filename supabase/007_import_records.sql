-- MariluStudio: импорт записей из YClients
-- Выполнить один раз в Supabase → SQL Editor (после 006_client_stats.sql)

-- метка записи из YClients, чтобы повторный импорт не задваивал записи
alter table public.appointments add column if not exists ext_id text;
do $$ begin
  alter table public.appointments add constraint appointments_studio_ext_uniq unique (studio_id, ext_id);
exception when duplicate_object or duplicate_table then null; end $$;

create or replace function public.notify_appt() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare kind text; ev uuid; rec jsonb; om uuid; nm uuid; sid uuid;
begin
  -- записи, загруженные импортом из YClients, не рассылают пуши
  if tg_op = 'INSERT' and new.ext_id is not null then return new; end if;
  if tg_op = 'INSERT' then
    kind := 'new'; rec := to_jsonb(new); nm := new.member_id; sid := new.studio_id;
  elsif tg_op = 'DELETE' then
    if old.status = 'cancelled' then return old; end if;
    kind := 'deleted'; rec := to_jsonb(old); om := old.member_id; sid := old.studio_id;
  else
    rec := to_jsonb(new); sid := new.studio_id; nm := new.member_id; om := old.member_id;
    if new.status = 'cancelled' and old.status <> 'cancelled' then kind := 'cancelled';
    elsif new.member_id is distinct from old.member_id then kind := 'reassigned';
    elsif new.day <> old.day or new.start_min <> old.start_min or new.duration <> old.duration
       or new.service_ids <> old.service_ids or (old.status = 'cancelled' and new.status <> 'cancelled') then kind := 'changed';
    else return new; -- статус «пришёл», комментарий и т.п. — без пуша
    end if;
  end if;
  insert into public.push_events (studio_id, kind, appt, old_member_id, new_member_id, actor)
  values (sid, kind, rec, om, nm, auth.uid()) returning id into ev;
  perform net.http_post(
    url := 'https://jnmhjrpdjzswcgguxyst.supabase.co/functions/v1/send-push',
    body := jsonb_build_object('event_id', ev),
    headers := '{"Content-Type":"application/json"}'::jsonb
  );
  if tg_op = 'DELETE' then return old; end if;
  return new;
exception when others then
  if tg_op = 'DELETE' then return old; end if;
  return new; -- уведомление никогда не мешает сохранить запись
end $$;
