# E-mail transacional (SMTP próprio via Resend)

O serviço de e-mail embutido do Supabase é limitado a poucos envios por
hora e é marcado como "só para desenvolvimento" — com uma leva de
cadastros reais, a maioria dos e-mails de confirmação simplesmente não
chega, sem erro nenhum pro usuário ou pra você. Resend resolve isso: free
tier de 3.000 e-mails/mês (100/dia), e é só trocar a configuração de SMTP
no painel do Supabase — nada muda no código do app.

## Parte manual (~10 min) 👤 Jucimar

### 1. Conta no Resend

1. Acesse [resend.com](https://resend.com) → criar conta (pode ser com o
   Google).
2. Sem precisar configurar domínio próprio, o Resend já libera o
   remetente de teste `onboarding@resend.dev` — suficiente pra começar.
   Quando quiser enviar como `naoresponda@seudominio.com`, verifique um
   domínio em **Domains → Add Domain** (exige configurar DNS — deixe pra
   quando tiver um domínio para o app).
3. **API Keys → Create API Key** → nome `comprafacil-supabase`,
   permissão **Sending access**. Copie a chave (começa com `re_...`) —
   só aparece uma vez.

### 2. Supabase

**Authentication → Emails → SMTP Settings** (nome do menu pode variar
um pouco conforme a versão do painel — procure por "SMTP" dentro de
Authentication):

- **Enable Custom SMTP**: ligado
- **Sender email**: `onboarding@resend.dev` (ou o seu, se já verificou
  domínio)
- **Sender name**: `Lista Fácil`
- **Host**: `smtp.resend.com`
- **Port**: `465`
- **Username**: `resend` (literal, não é o seu e-mail)
- **Password**: a API key do passo 1 (`re_...`)
- Save

### 3. Testar

Cadastre uma conta nova (e-mail que você acesse de verdade) pelo app ou
por **Authentication → Users → Add user** e confira se o e-mail de
confirmação chega — inclusive na caixa de spam na primeira vez.

## Observações

- A API key do Resend é um segredo — trate como senha. Se vazar (ex.:
  print de tela, repositório), revogue em **API Keys** e gere outra.
- O limite do Resend é por conta Resend, não por domínio — dá pra manter
  `onboarding@resend.dev` por um bom tempo antes de precisar de domínio
  próprio.
- Isso cobre os e-mails do Supabase Auth (confirmação de cadastro, reset
  de senha, magic link). Não afeta as notificações push (FCM,
  `docs/FCM_PUSH.md`) nem SMS.
