-- Migração 006: colunas que o protocolo de sync exigia e não existiam.
-- Cole no SQL Editor do Supabase e execute.
--
-- Corrige três falhas de sincronização (schema local v8):
--   1. reminders.deleted_at   — o app apagava do servidor todo lembrete
--      ausente no banco local, zerando os lembretes de quem reinstalava.
--   2. monthly_budgets.updated_at — sem carimbo não havia desempate; o
--      pull sobrescrevia o valor local e ainda limpava o isDirty.
--   3. price_records.updated_at — o cursor do pull usava `date` (data da
--      compra), então lançamento retroativo nunca descia nos aparelhos.

-- ---------- 1. Lembretes: soft delete ----------

alter table public.reminders
  add column if not exists deleted_at timestamptz;

-- O cron busca por (enabled, next_date); sem o deleted_at no índice, um
-- lembrete excluído continua sendo varrido a cada minuto.
create index if not exists reminders_due_idx
  on public.reminders (enabled, next_date)
  where deleted_at is null;

-- ---------- 2. Orçamento mensal: last-write-wins ----------

alter table public.monthly_budgets
  add column if not exists updated_at timestamptz;

update public.monthly_budgets set updated_at = now() where updated_at is null;

alter table public.monthly_budgets
  alter column updated_at set default now();
alter table public.monthly_budgets
  alter column updated_at set not null;

-- ---------- 3. Histórico de preços: cursor de sync ----------

alter table public.price_records
  add column if not exists updated_at timestamptz;

-- Backfill com a data da compra: sem isto, um aparelho novo (last_sync
-- no ano 2000) filtraria por `updated_at > ...` e não traria nada, já
-- que NULL nunca satisfaz a comparação.
update public.price_records set updated_at = date where updated_at is null;

alter table public.price_records
  alter column updated_at set default now();
alter table public.price_records
  alter column updated_at set not null;

create index if not exists price_records_sync_idx
  on public.price_records (family_id, updated_at);

-- ---------- 4. Edge Function ----------
-- Reimplante `supabase/functions/send-push/index.ts`: a consulta dos
-- lembretes vencidos agora precisa ignorar os tombstones, senão lembrete
-- excluído continua disparando push.
