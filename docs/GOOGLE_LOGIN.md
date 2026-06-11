# Login com Google (OAuth 2.0)

Fluxo nativo: `google_sign_in` (seletor de contas do Android) → `idToken` →
`supabase.auth.signInWithIdToken`. Sem navegador, sem deep links.

## Parte manual (~10 min) 👤 Jucimar

### 1. Pegar o SHA-1 do certificado de debug

No terminal, dentro de `comprafacil/android`:

```bash
.\gradlew signingReport
```

Procure o bloco `Variant: debug` e copie o valor de **SHA1**
(formato `AA:BB:CC:...`).

### 2. Google Cloud Console

1. Acesse [console.cloud.google.com](https://console.cloud.google.com) (mesma conta Google sua).
2. Crie um projeto: **CompraFacil**.
3. Menu **APIs e serviços → Tela de permissão OAuth**:
   - Tipo: **Externo** → nome do app "CompraFacil", seu e-mail de suporte → salvar tudo no padrão.
   - Em "Público-alvo", clique em **Publicar app** (escopos básicos de e-mail/perfil não exigem verificação do Google).
4. Menu **APIs e serviços → Credenciais → Criar credenciais → ID do cliente OAuth**, DUAS vezes:

   **a) Tipo: Aplicativo da Web** (nome: `Supabase`)
   - URIs de redirecionamento autorizados:
     `https://ycvrrroavefazgyuuwua.supabase.co/auth/v1/callback`
   - Anote o **Client ID** e o **Client Secret** → usados no Supabase e no app.

   **b) Tipo: Android** (nome: `CompraFacil Android`)
   - Nome do pacote: `com.jucimar.comprafacil`
   - Impressão digital SHA-1: a do passo 1
   - (não gera secret — só registra o app)

### 3. Supabase

**Authentication → Sign In / Up → Providers → Google**:
- **Enable**: ligado
- **Client ID**: o Client ID **Web** (do passo 2a)
- **Client Secret**: o secret **Web**
- **Authorized Client IDs** (campo para login nativo): cole também o Client ID **Web**
- Save

### 4. No projeto

Adicione ao seu `lib/core/config/env.dart` (NÃO no example):

```dart
  static const googleWebClientId =
      'SEU-CLIENT-ID-WEB.apps.googleusercontent.com';
```

## Observações

- O botão "Entrar com Google" aparece apenas no Android (no Windows continua e-mail/senha).
- Cadastro por e-mail continua aberto — Google e e-mail são complementares; contas com o mesmo e-mail são unificadas pelo Supabase.
- **Release futuro**: ao gerar a keystore de release/Play Store, repita o passo 1-2b com o SHA-1 de release (pode adicionar mais de um SHA-1 no mesmo client Android).
- Para produção, reative o **Confirm email** no Supabase (Authentication → Sign In / Up → Email).
