# Push via servidor (FCM) — Fase final de notificações

Objetivo: notificações que chegam **com o app fechado**, em qualquer aparelho
(inclusive Xiaomi), disparadas pelo servidor:

1. **Atividade da família**: "Maria adicionou Café à lista" / "Maria concluiu a compra".
2. **Lembretes confiáveis**: o servidor agenda e envia na hora certa.

## Arquitetura

```text
App (token FCM) → tabela device_tokens (Supabase)
Mudança na lista → trigger/Edge Function → FCM → push nos aparelhos da família
Lembretes → tabela reminders remota + pg_cron (a cada minuto) → FCM
```

## Parte manual 👤 Jucimar (~15 min)

### 1. Criar projeto Firebase

1. [console.firebase.google.com](https://console.firebase.google.com) → **Adicionar projeto** → nome `lista-facil` → pode desativar o Analytics.
2. No projeto → ícone **Android** (Adicionar app):
   - Pacote: `com.jucimar.comprafacil`
   - Apelido: Lista Fácil
3. **Baixar `google-services.json`** → salvar em `android/app/google-services.json`.
4. Engrenagem → **Configurações do projeto → Contas de serviço** → **Gerar nova chave privada** → baixa um `.json` (NÃO commitar!). Esse arquivo é usado pela Edge Function do Supabase para enviar pushes.

### 2. Supabase — secrets da Edge Function

Será necessário o [CLI do Supabase](https://supabase.com/docs/guides/cli) OU configurar pelo painel
(Edge Functions → Secrets): criar o secret `FIREBASE_SERVICE_ACCOUNT` com o
conteúdo do json da conta de serviço.

### 3. Implementado no código ✔ (Claude)

- [x] deps `firebase_core` + `firebase_messaging` e plugin Gradle `google-services`
- [x] registro do token FCM na tabela `device_tokens` (re-registra se mudar)
- [x] migração `004_push.sql`: device_tokens, reminders remoto, triggers de atividade (item adicionado, compra concluída), pg_cron 1/min
- [x] Edge Function `send-push` (`supabase/functions/send-push/index.ts`)
- [x] lembretes espelhados no Supabase a cada sync (criar/editar/excluir)

### 4. Passos finais no painel do Supabase 👤 Jucimar

1. **SQL Editor** → colar e executar `supabase/migrations/004_push.sql`
   (URL e segredo já preenchidos).
2. **Edge Functions → Deploy a new function** (via editor do painel):
   - Nome: `send-push`
   - Cole o conteúdo de `supabase/functions/send-push/index.ts`
   - Deploy
3. Na função `send-push` → **Details/Settings** → DESATIVAR
   **"Enforce JWT verification"** (as chamadas vêm do banco, protegidas
   pelo header secreto).
4. **Edge Functions → Secrets** → adicionar:
   - `FIREBASE_SERVICE_ACCOUNT` = conteúdo INTEIRO do json da conta de
     serviço (Firebase → Configurações → Contas de serviço → Gerar chave)
   - `CRON_SECRET` = um valor aleatório só seu (ex.: saída de
     `openssl rand -hex 16`). **Não commite esse valor** — quem o tiver
     consegue disparar push para os aparelhos da família. Use o MESMO
     valor nas 3 ocorrências de `COLE_AQUI_O_CRON_SECRET` em
     `supabase/migrations/004_push.sql` antes de executar a migração.

### 5. Teste

1. `flutter pub get` + `flutter build apk --release` → instalar nos 2 celulares.
2. Aparelho A adiciona um item → aparelho B recebe push em segundos
   (com o app fechado!).
3. Criar lembrete para daqui a 2 min → fechar o app → push chega via
   servidor (sem depender de Início automático/bateria da MIUI).

## Custos

Tudo no plano grátis: FCM é gratuito e ilimitado; Edge Functions e pg_cron
estão no free tier do Supabase para esse volume (uso familiar).
