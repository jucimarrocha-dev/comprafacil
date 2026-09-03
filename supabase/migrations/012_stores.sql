-- Migração 012: mercado vira entidade (stores)
--
-- POR QUE EXISTE: até aqui "mercado" era só um texto digitado
-- (store_name) em shopping_lists e price_records — impossível comparar
-- por região, detectar por localização ou saber se duas compras foram
-- no mesmo lugar. Esta migração cria a tabela e liga as duas tabelas que
-- já existem a ela, sem tirar store_name (compras antigas continuam
-- lendo certo; storeId é preenchido a partir de agora, retroativo é
-- consolidação à parte).
--
-- Rode ANTES de instalar a versão do app que manda store_id no push —
-- senão o upsert de shopping_lists/price_records falha por coluna
-- inexistente e para tudo que vem depois no push (mesmo padrão do
-- incidente de inventory_items.deleted_at, migração 008).

create table if not exists public.stores (
  id         uuid primary key,
  family_id  uuid not null references public.families (id) on delete cascade,
  name       text not null,
  chain      text,
  address    text,
  cnpj       text,
  lat        numeric,
  lng        numeric,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz
);

create index if not exists stores_sync_idx
  on public.stores (family_id, updated_at);

alter table public.stores enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'stores'
      and policyname = 'family members all'
  ) then
    create policy "family members all" on public.stores
      for all
      using (family_id in (select public.my_family_ids()))
      with check (family_id in (select public.my_family_ids()));
  end if;
end $$;

alter table public.shopping_lists
  add column if not exists store_id uuid references public.stores (id);
alter table public.price_records
  add column if not exists store_id uuid references public.stores (id);

-- ---------- Conferência ----------
-- Deve listar 3 linhas.
select table_name, column_name
from information_schema.columns
where table_schema = 'public'
  and (
    (table_name = 'stores' and column_name = 'id') or
    (table_name = 'shopping_lists' and column_name = 'store_id') or
    (table_name = 'price_records' and column_name = 'store_id')
  )
order by table_name, column_name;
