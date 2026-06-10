-- Migração 002: mercado da compra (comparador de preços)
-- Cole no SQL Editor do Supabase e execute.

alter table public.shopping_lists add column if not exists store_name text;
