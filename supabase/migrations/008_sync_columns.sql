-- Migração 008: garante TODAS as colunas que o app envia hoje.
--
-- POR QUE EXISTE: o push do sync é sequencial (categorias → produtos →
-- listas → itens → estoque → preços → lembretes → orçamento). Se um
-- upsert falha por coluna inexistente, tudo que vem depois nunca sobe —
-- e o bloco dos lembretes ainda engole o erro num `catch`, então o
-- sintoma é uma tabela vazia sem nenhuma mensagem.
--
-- Foi o que aconteceu: `inventory_items.deleted_at` tinha ficado só num
-- ALTER solto no fim do schema.sql, fora das migrações numeradas. Sem
-- ela, o estoque quebrava o push e os lembretes nunca chegavam.
--
-- Tudo aqui é `if not exists`: rodar de novo não faz mal, e rodar sem
-- saber o que falta é seguro. Se você já executou a 006, as linhas dela
-- simplesmente não fazem nada.

-- ---------- Estoque: soft delete ----------
alter table public.inventory_items
  add column if not exists deleted_at timestamptz;

-- ---------- Lembretes: carimbo + soft delete ----------
alter table public.reminders
  add column if not exists updated_at timestamptz not null default now();
alter table public.reminders
  add column if not exists deleted_at timestamptz;

-- ---------- Orçamento mensal: desempate do last-write-wins ----------
alter table public.monthly_budgets
  add column if not exists updated_at timestamptz;
update public.monthly_budgets set updated_at = now() where updated_at is null;
alter table public.monthly_budgets alter column updated_at set default now();
alter table public.monthly_budgets alter column updated_at set not null;

-- ---------- Histórico de preços: cursor separado da data da compra ----------
alter table public.price_records
  add column if not exists updated_at timestamptz;
update public.price_records set updated_at = date where updated_at is null;
alter table public.price_records alter column updated_at set default now();
alter table public.price_records alter column updated_at set not null;

-- ---------- Índices do pull incremental ----------
create index if not exists price_records_sync_idx
  on public.price_records (family_id, updated_at);
create index if not exists reminders_due_idx
  on public.reminders (enabled, next_date)
  where deleted_at is null;

-- ---------- Conferência ----------
-- Deve listar 6 linhas. Se faltar alguma, o push do app trava naquela
-- tabela e tudo depois dela para de sincronizar.
select table_name, column_name
from information_schema.columns
where table_schema = 'public'
  and (
    (table_name = 'inventory_items' and column_name = 'deleted_at') or
    (table_name = 'reminders'       and column_name in ('updated_at','deleted_at')) or
    (table_name = 'monthly_budgets' and column_name = 'updated_at') or
    (table_name = 'price_records'   and column_name = 'updated_at') or
    (table_name = 'shopping_lists'  and column_name = 'store_name')
  )
order by table_name, column_name;
