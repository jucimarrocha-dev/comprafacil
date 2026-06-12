-- Migração 004: push via servidor (FCM)
-- Cole no SQL Editor do Supabase e execute.
-- A URL do projeto e o segredo já estão preenchidos.

create extension if not exists pg_cron;
create extension if not exists pg_net;

-- ---------- Tokens dos aparelhos ----------

create table public.device_tokens (
  token      text primary key,
  user_id    uuid not null references auth.users (id) on delete cascade,
  family_id  uuid not null references public.families (id) on delete cascade,
  platform   text not null default 'android',
  updated_at timestamptz not null default now()
);

alter table public.device_tokens enable row level security;
create policy "own tokens" on public.device_tokens
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ---------- Lembretes server-side ----------

create table public.reminders (
  id          uuid primary key,
  user_id     uuid not null references auth.users (id) on delete cascade,
  family_id   uuid not null,
  title       text not null,
  next_date   timestamptz not null,
  repeat_days int,
  enabled     boolean not null default true
);

alter table public.reminders enable row level security;
create policy "own reminders" on public.reminders
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

create index on public.reminders (enabled, next_date);

-- ---------- Atividade da família: novo item → push ----------

create or replace function public.notify_item_added()
returns trigger
language plpgsql
security definer
as $$
begin
  perform net.http_post(
    url := 'https://ycvrrroavefazgyuuwua.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', 'lf_push_x9K2mQ7vR4tB8nW3'
    ),
    body := jsonb_build_object(
      'type', 'activity',
      'family_id', new.family_id,
      'actor', auth.uid(),
      'title', '🛒 Lista Fácil',
      'body', 'Novo item adicionado à lista da família'
    )
  );
  return new;
end;
$$;

create trigger on_item_added
  after insert on public.list_items
  for each row execute function public.notify_item_added();

-- Compra concluída → push
create or replace function public.notify_list_completed()
returns trigger
language plpgsql
security definer
as $$
begin
  if new.status = 2 and (old.status is distinct from 2) then
    perform net.http_post(
      url := 'https://ycvrrroavefazgyuuwua.supabase.co/functions/v1/send-push',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-cron-secret', 'lf_push_x9K2mQ7vR4tB8nW3'
      ),
      body := jsonb_build_object(
        'type', 'activity',
        'family_id', new.family_id,
        'actor', auth.uid(),
        'title', '🛒 Lista Fácil',
        'body', 'Compra "' || new.name || '" concluída! 🎉'
      )
    );
  end if;
  return new;
end;
$$;

create trigger on_list_completed
  after update on public.shopping_lists
  for each row execute function public.notify_list_completed();

-- ---------- Lembretes: verificação a cada minuto (pg_cron) ----------

select cron.schedule(
  'send-reminders',
  '* * * * *',
  $$
  select net.http_post(
    url := 'https://ycvrrroavefazgyuuwua.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', 'lf_push_x9K2mQ7vR4tB8nW3'
    ),
    body := jsonb_build_object('type', 'reminders')
  );
  $$
);
