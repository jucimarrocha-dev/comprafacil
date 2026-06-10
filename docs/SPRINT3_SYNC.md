# Sprint 3 — Sincronização familiar (Supabase)

Estratégia: **PC primeiro** (login e-mail/senha + sync no Windows), celular com login Google **na fase final**.

## Visão geral

```text
App (Drift local)  ←→  SyncService  ←→  Supabase (Postgres + Auth + Realtime + Storage)
```

- O app continua **offline-first**: tudo grava local primeiro, o sync roda por cima.
- `isDirty` marca o que precisa subir; `updatedAt` resolve conflitos (last-write-wins).
- Realtime: mudanças da família chegam por subscription e fazem upsert local.

## Fase A — Setup do Supabase (manual, ~15 min) 👤 Jucimar

1. Criar conta em [supabase.com](https://supabase.com) → **New project** (nome: `comprafacil`, região: São Paulo). Guarde a senha do banco.
2. **SQL Editor** → colar o conteúdo de `supabase/schema.sql` → Run.
3. **Storage** → New bucket → nome `product-photos`, privado.
4. **Authentication > Providers**: Email já vem habilitado. Em *Settings*, desative "Confirm email" por enquanto (facilita o teste; reative depois).
5. **Settings > API**: copiar `Project URL` e `anon public key`.
6. Criar o arquivo `lib/core/config/env.dart` (já está no .gitignore) a partir do modelo `env.example.dart`, colando URL e key.

## Fase B — Auth no app (e-mail/senha)

1. Dep: `supabase_flutter`.
2. `Supabase.initialize(url, anonKey)` no `main.dart`.
3. Feature `auth/`: tela de login/cadastro (e-mail + senha), provider `authStateProvider` (Stream de sessão).
4. GoRouter `redirect`: sem sessão → `/login`. **Modo offline continua funcionando**: botão "Usar sem conta" mantém o app 100% local (sync desativado).

## Fase C — Família

1. Feature `family/`: após login, se o usuário não tem família → tela "Criar família" ou "Entrar com código".
2. Criar: insert em `families` (trigger torna o criador owner; `invite_code` é gerado).
3. Entrar: chamar a function `join_family(code)` via RPC.
4. Tela mostra o código de convite com botão copiar/compartilhar (a esposa usa esse código no app dela).

## Fase D — Sync engine

Núcleo do sprint. `core/sync/sync_service.dart`:

1. **Push**: para cada tabela, `WHERE isDirty = 1` → upsert no Supabase (mapeando camelCase ↔ snake_case + `family_id`) → ao confirmar, `isDirty = 0`.
2. **Pull**: `WHERE family_id = X AND updated_at > :lastSyncAt` → upsert local *somente se* `updated_at` remoto > local (last-write-wins). Guardar `lastSyncAt` em shared_preferences.
3. **Realtime**: subscription nas tabelas publicadas → cada evento faz upsert local (mesma regra do pull).
4. **Gatilhos**: sync ao abrir o app, após cada escrita local (debounce ~3s) e ao reconectar.
5. **Bootstrap**: no primeiro login, dados locais existentes recebem `family_id` e sobem todos (migração do uso offline anterior).
6. Indicador na UI: ícone de nuvem (sincronizado / pendente / offline) na home.

Decisões já tomadas no schema local que pagam aqui: UUIDs (passo zero de migração), `isDirty` (fila de push), `updatedAt` (conflitos), soft delete (propagação de exclusões).

## Fase E — Fotos no Storage

1. Upload para `product-photos/<family_id>/<product_id>.jpg` no push.
2. `photo_url` remoto guarda o path; download lazy no outro dispositivo.

## Fase F — Final (celular)

1. `flutter run` no Android (depuração USB).
2. **Login Google**: configurar provider Google no Supabase (Client ID/Secret do Google Cloud Console) + `signInWithOAuth` no app.
3. Notificações locais reais (orçamento 80/90/100%, estoque acabando) — `flutter_local_notifications`.
4. Teste real: dois aparelhos, mesma família, marcar item de um lado e ver atualizar do outro.

## Riscos conhecidos

| Risco | Mitigação |
|---|---|
| Conflito de edição simultânea | Last-write-wins por `updated_at` é suficiente para listas de compras |
| Relógio do dispositivo errado | Aceitável no MVP; depois trocar por timestamp do servidor no push |
| Categorias divergentes entre membros | No bootstrap da família, o primeiro membro publica as dele; demais adotam |
| Custo | Plano grátis cobre uso familiar com folga |
