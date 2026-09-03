-- =============================================================
-- CompraFacil — Schema do banco remoto (Supabase / Postgres)
-- Cole este arquivo inteiro no SQL Editor do Supabase e execute.
-- Espelha o schema local (Drift) + famílias + RLS.
-- =============================================================

-- ---------- Famílias ----------

create table public.families (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  invite_code text not null unique default substr(md5(random()::text), 1, 8),
  created_at  timestamptz not null default now()
);

create table public.family_members (
  family_id uuid not null references public.families (id) on delete cascade,
  user_id   uuid not null references auth.users (id) on delete cascade,
  role      text not null default 'member', -- 'owner' | 'member'
  joined_at timestamptz not null default now(),
  primary key (family_id, user_id)
);

-- ---------- Tabelas espelho do app ----------
-- ids vêm do cliente (UUID v4 gerado no app — nunca colidem).
-- updated_at decide conflitos (last-write-wins).
-- deleted_at propaga exclusões (soft delete).

create table public.categories (
  id          uuid primary key,
  family_id   uuid not null references public.families (id) on delete cascade,
  name        text not null,
  icon        text not null default '🛒',
  aisle_order int  not null default 0,
  updated_at  timestamptz not null default now()
);

create table public.products (
  id           uuid primary key,
  family_id    uuid not null references public.families (id) on delete cascade,
  name         text not null,
  brand        text,
  category_id  uuid,
  photo_url    text,            -- no remoto é URL do Storage (local: path)
  barcode      text,
  notes        text,
  default_unit text not null default 'un',
  -- tamanho da embalagem normalizado (g ou ml) — preço por kg/L no
  -- comparador. Null = desconhecido (cadastro manual ou base sem dado).
  package_quantity numeric,
  package_unit     text,
  created_at   timestamptz not null,
  updated_at   timestamptz not null,
  deleted_at   timestamptz
);

-- Mercado como entidade — não mais só um nome digitado. CNPJ e lat/lng
-- chegam quando o app detecta o mercado pela localização; até lá ficam
-- null, e o mercado existe só com o nome.
create table public.stores (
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

create table public.shopping_lists (
  id           uuid primary key,
  family_id    uuid not null references public.families (id) on delete cascade,
  name         text not null,
  budget       numeric,
  store_id     uuid references public.stores (id),
  status       int not null default 0,  -- 0 planning | 1 shopping | 2 done | 3 archived
  created_at   timestamptz not null,
  updated_at   timestamptz not null,
  completed_at timestamptz,
  deleted_at   timestamptz
);

create table public.list_items (
  id         uuid primary key,
  family_id  uuid not null references public.families (id) on delete cascade,
  list_id    uuid not null,
  product_id uuid not null,
  quantity   numeric not null default 1,
  unit_price numeric,
  is_checked boolean not null default false,
  note       text,
  sort_order bigint not null default 0,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz
);

create table public.inventory_items (
  id           uuid primary key,
  family_id    uuid not null references public.families (id) on delete cascade,
  product_id   uuid not null,
  quantity     numeric not null default 0,
  min_quantity numeric not null default 1,
  updated_at   timestamptz not null,
  deleted_at   timestamptz
);

create table public.price_records (
  id         uuid primary key,
  family_id  uuid not null references public.families (id) on delete cascade,
  product_id uuid not null,
  price      numeric not null,
  store_name text,
  store_id   uuid references public.stores (id),
  -- date = data DA COMPRA (pode ser retroativa).
  -- updated_at = cursor do sync. São coisas diferentes: usar `date` como
  -- cursor fazia lançamento retroativo nunca descer nos outros aparelhos.
  date       timestamptz not null,
  updated_at timestamptz not null default now()
);

create table public.monthly_budgets (
  id          uuid primary key,
  family_id   uuid not null references public.families (id) on delete cascade,
  year        int not null,
  month       int not null,
  limit_value numeric not null,
  updated_at  timestamptz not null default now()
);

-- Índices para o pull incremental (where updated_at > last_sync)
create index on public.products (family_id, updated_at);
create index on public.stores (family_id, updated_at);
create index on public.shopping_lists (family_id, updated_at);
create index on public.list_items (family_id, updated_at);
create index on public.inventory_items (family_id, updated_at);
create index on public.price_records (family_id, updated_at);
create index on public.list_items (list_id);

-- ---------- Row Level Security ----------
-- Cada usuário só enxerga dados das famílias das quais é membro.

alter table public.families        enable row level security;
alter table public.family_members  enable row level security;
alter table public.categories      enable row level security;
alter table public.products        enable row level security;
alter table public.stores          enable row level security;
alter table public.shopping_lists  enable row level security;
alter table public.list_items      enable row level security;
alter table public.inventory_items enable row level security;
alter table public.price_records   enable row level security;
alter table public.monthly_budgets enable row level security;

-- Função auxiliar: famílias do usuário logado
create or replace function public.my_family_ids()
returns setof uuid
language sql
security definer
stable
as $$
  select family_id from public.family_members where user_id = auth.uid();
$$;

-- families: membro lê; qualquer autenticado cria (vira owner via trigger)
create policy "members read family" on public.families
  for select using (id in (select public.my_family_ids()));
create policy "authenticated create family" on public.families
  for insert with check (auth.uid() is not null);

-- family_members: membro lê os colegas; entrar é via função join_family
create policy "members read members" on public.family_members
  for select using (family_id in (select public.my_family_ids()));
create policy "self insert" on public.family_members
  for insert with check (user_id = auth.uid());

-- Política padrão para as tabelas de dados
do $$
declare t text;
begin
  foreach t in array array[
    'categories','products','stores','shopping_lists','list_items',
    'inventory_items','price_records','monthly_budgets'
  ] loop
    execute format(
      'create policy "family members all" on public.%I
         for all
         using (family_id in (select public.my_family_ids()))
         with check (family_id in (select public.my_family_ids()));',
      t
    );
  end loop;
end $$;

-- ---------- Funções ----------

-- Criador da família vira owner automaticamente
create or replace function public.handle_new_family()
returns trigger
language plpgsql
security definer
as $$
begin
  insert into public.family_members (family_id, user_id, role)
  values (new.id, auth.uid(), 'owner');
  return new;
end;
$$;

create trigger on_family_created
  after insert on public.families
  for each row execute function public.handle_new_family();

-- Entrar numa família pelo código de convite
create or replace function public.join_family(code text)
returns uuid
language plpgsql
security definer
as $$
declare fid uuid;
begin
  select id into fid from public.families where invite_code = lower(code);
  if fid is null then
    raise exception 'Código de convite inválido';
  end if;
  insert into public.family_members (family_id, user_id)
  values (fid, auth.uid())
  on conflict do nothing;
  return fid;
end;
$$;

-- Membros da família, com e-mail (auth.users não é legível via RLS normal)
create or replace function public.my_family_members()
returns table (
  family_id  uuid,
  user_id    uuid,
  email      text,
  role       text,
  joined_at  timestamptz
)
language sql
security definer
stable
as $$
  select fm.family_id, fm.user_id, u.email, fm.role, fm.joined_at
  from public.family_members fm
  join auth.users u on u.id = fm.user_id
  where fm.family_id in (select public.my_family_ids());
$$;

-- Remove um membro. Só o dono; e o dono não pode remover a si mesmo.
create or replace function public.remove_family_member(target_user_id uuid)
returns void
language plpgsql
security definer
as $$
declare
  fid uuid;
  caller_role text;
begin
  select family_id, role into fid, caller_role
  from public.family_members
  where user_id = auth.uid()
  limit 1;

  if fid is null then
    raise exception 'Você não pertence a nenhuma família';
  end if;

  if caller_role <> 'owner' then
    raise exception 'Só o dono da família pode remover membros';
  end if;

  if target_user_id = auth.uid() then
    raise exception 'O dono não pode remover a si mesmo';
  end if;

  delete from public.family_members
  where family_id = fid and user_id = target_user_id;
end;
$$;

-- Gera um novo código de convite, invalidando o anterior. Só o dono.
create or replace function public.regenerate_invite_code()
returns text
language plpgsql
security definer
as $$
declare
  fid uuid;
  caller_role text;
  new_code text;
begin
  select family_id, role into fid, caller_role
  from public.family_members
  where user_id = auth.uid()
  limit 1;

  if fid is null then
    raise exception 'Você não pertence a nenhuma família';
  end if;

  if caller_role <> 'owner' then
    raise exception 'Só o dono da família pode revogar o código de convite';
  end if;

  new_code := substr(md5(random()::text || clock_timestamp()::text), 1, 8);
  update public.families set invite_code = new_code where id = fid;
  return new_code;
end;
$$;

-- ---------- Realtime ----------
-- Habilita o broadcast de mudanças para o app

alter publication supabase_realtime add table public.shopping_lists;
alter publication supabase_realtime add table public.list_items;
alter publication supabase_realtime add table public.products;
alter publication supabase_realtime add table public.inventory_items;

-- ---------- Storage (fotos de produtos) ----------
-- Crie também um bucket chamado 'product-photos' (Storage > New bucket,
-- privado) e adicione as policies abaixo:

create policy "family members read photos" on storage.objects
  for select using (
    bucket_id = 'product-photos'
    and (storage.foldername(name))[1]::uuid in (select public.my_family_ids())
  );

create policy "family members upload photos" on storage.objects
  for insert with check (
    bucket_id = 'product-photos'
    and (storage.foldername(name))[1]::uuid in (select public.my_family_ids())
  );

-- ---------- Storage (foto de perfil) ----------
-- Crie também um bucket chamado 'avatars' (Storage > New bucket, privado)
-- e adicione as policies abaixo. Caminho do arquivo: '<user_id>.jpg' (sem
-- pasta — é por isso que aqui usa split_part(name, '.', 1) em vez de
-- storage.foldername, que é para caminhos com "/").

create policy "family members read avatars" on storage.objects
  for select using (
    bucket_id = 'avatars'
    and split_part(name, '.', 1)::uuid in (
      select fm2.user_id
      from public.family_members fm1
      join public.family_members fm2 on fm2.family_id = fm1.family_id
      where fm1.user_id = auth.uid()
    )
  );

create policy "self insert avatar" on storage.objects
  for insert with check (
    bucket_id = 'avatars'
    and split_part(name, '.', 1)::uuid = auth.uid()
  );

create policy "self update avatar" on storage.objects
  for update using (
    bucket_id = 'avatars'
    and split_part(name, '.', 1)::uuid = auth.uid()
  )
  with check (
    bucket_id = 'avatars'
    and split_part(name, '.', 1)::uuid = auth.uid()
  );

-- ---------- Migrações incrementais ----------
-- Se o projeto Supabase já existia antes desta linha, rode só o bloco
-- abaixo no SQL Editor (o `create table` acima vai falhar por já existir,
-- mas isso é esperado — é só para instalações novas).

-- Estoque agora usa soft delete (deleted_at) em vez de excluir a linha,
-- para a exclusão propagar corretamente pelo sync (last-write-wins).
alter table public.inventory_items add column if not exists deleted_at timestamptz;
