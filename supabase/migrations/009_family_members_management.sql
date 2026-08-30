-- Migração 009: gerenciar membros da família (listar, remover, revogar convite)
--
-- POR QUE EXISTE: o código de convite de uma família nunca expira e nunca
-- pode ser trocado, e ninguém consegue ver quem entrou nem tirar alguém.
-- Isso é um furo de privacidade em produção, não só uma funcionalidade
-- faltando: qualquer pessoa que já teve o código uma vez tem acesso
-- permanente às listas e ao estoque da família.
--
-- Três funções, todas `security definer` porque `family_members` não tem
-- (e não deve ganhar) policy de update/delete direta — só passam por aqui:
--
-- 1. my_family_members()     — lista os membros da minha família, com e-mail
--                               (auth.users não é legível via RLS normal)
-- 2. remove_family_member()  — só o dono remove, e não remove a si mesmo
-- 3. regenerate_invite_code() — só o dono; invalida o código antigo na hora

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

-- ---------- Conferência ----------
-- Deve listar as 3 funções.
select routine_name
from information_schema.routines
where routine_schema = 'public'
  and routine_name in (
    'my_family_members', 'remove_family_member', 'regenerate_invite_code'
  )
order by routine_name;
