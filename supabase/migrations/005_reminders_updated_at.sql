-- Migração 005: updated_at nos lembretes (corrige corrida app × cron)
-- Cole no SQL Editor do Supabase e execute.

alter table public.reminders
  add column if not exists updated_at timestamptz not null default now();
