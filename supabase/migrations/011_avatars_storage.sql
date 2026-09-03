-- Migração 011: foto de perfil (avatares)
--
-- Requer um passo manual que SQL não faz sozinho: crie o bucket antes de
-- rodar isto.
--   Supabase → Storage → New bucket → nome "avatars" → privado (Public
--   bucket DESLIGADO).
--
-- Caminho de cada arquivo: '<user_id>.jpg', direto na raiz do bucket (sem
-- pasta) — por isso as policies usam split_part(name, '.', 1) em vez de
-- storage.foldername, que é para caminhos com "/" (como product-photos).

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

-- ---------- Conferência ----------
-- Deve listar as 3 policies.
select policyname
from pg_policies
where schemaname = 'storage'
  and tablename = 'objects'
  and policyname like '%avatar%'
order by policyname;
