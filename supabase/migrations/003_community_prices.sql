-- Migração 003: preços comunitários (comparador colaborativo)
-- Cole no SQL Editor do Supabase e execute.
--
-- Preços ANÔNIMOS: apenas código de barras + nome + mercado + preço.
-- Sem family_id nem user_id — não é possível identificar quem publicou.

create table public.community_prices (
  id           uuid primary key,           -- id do price_record (idempotente)
  barcode      text not null,
  product_name text not null,
  store_name   text not null,
  price        numeric not null check (price > 0 and price < 100000),
  created_at   timestamptz not null default now()
);

create index on public.community_prices (barcode, created_at desc);

alter table public.community_prices enable row level security;

-- Qualquer usuário logado lê e contribui; ninguém altera ou apaga.
create policy "authenticated read" on public.community_prices
  for select using (auth.uid() is not null);
create policy "authenticated insert" on public.community_prices
  for insert with check (auth.uid() is not null);
