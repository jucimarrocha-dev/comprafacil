-- Migração 010: tamanho da embalagem em products (preço por kg/L)
--
-- POR QUE EXISTE: o push do sync e sequencial, e produtos vem antes de
-- praticamente tudo. Se o upsert de products falhar por coluna
-- inexistente, a lista inteira de tabelas depois dela para de subir --
-- foi exatamente o que aconteceu com inventory_items.deleted_at (ver
-- migração 008). Roda esta ANTES de instalar a versão do app que manda
-- package_quantity/package_unit no push.

alter table public.products
  add column if not exists package_quantity numeric;
alter table public.products
  add column if not exists package_unit text;

-- ---------- Conferência ----------
-- Deve listar 2 linhas.
select column_name
from information_schema.columns
where table_schema = 'public'
  and table_name = 'products'
  and column_name in ('package_quantity', 'package_unit')
order by column_name;
