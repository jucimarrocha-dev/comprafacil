# Publicação na Play Store — Lista Fácil

App em **v1.0.0+1**. Checklist completo da publicação.

## 1. Keystore de release (uma vez na vida — NÃO PERCA!)

```powershell
keytool -genkey -v -keystore D:\chaves\listafacil-release.jks `
  -keyalg RSA -keysize 2048 -validity 10000 -alias listafacil
```

(responda as perguntas; guarde as senhas num gerenciador. **Perder este
arquivo = nunca mais atualizar o app na loja.** Faça backup em nuvem.)

Crie `android/key.properties` (já está no .gitignore):

```properties
storeFile=D:\\chaves\\listafacil-release.jks
storePassword=SUA_SENHA
keyAlias=listafacil
keyPassword=SUA_SENHA
```

## 2. ⚠ SHA-1 de release no Google (senão o login Google quebra!)

```powershell
keytool -list -v -keystore D:\chaves\listafacil-release.jks -alias listafacil
```

Copie o **SHA1** e adicione no [Google Cloud Console](https://console.cloud.google.com)
→ Credenciais → cliente **Android** → *Adicionar impressão digital*
(mantém a de debug também — as duas convivem).

## 3. Gerar o App Bundle

```powershell
flutter build appbundle --release
```

Saída: `build\app\outputs\bundle\release\app-release.aab`

## 4. Play Console

1. [play.google.com/console](https://play.google.com/console) → conta de
   desenvolvedor (US$ 25, pagamento único).
2. **Criar app**: Lista Fácil • App • Gratuito • português (BR).
3. **Configuração do app** (painel obrigatório):
   - Política de privacidade:
     `https://jucimarrocha-dev.github.io/comprafacil-legal/privacy.html`
     (páginas hospedadas no GitHub Pages — repo público `comprafacil-legal`)
   - Acesso ao app: forneça uma conta de teste (e-mail+senha) para o revisor
   - Classificação de conteúdo: questionário → Livre
   - Público-alvo: 18+ (ou 13+; sem conteúdo infantil)
   - **Segurança dos dados** (Data Safety):
     - Coleta: e-mail (obrigatório, autenticação), conteúdo do usuário
       (listas/fotos, funcionalidade do app), **localização aproximada**
       (opcional, ACCESS_COARSE_LOCATION — sugerir o mercado ao concluir
       a compra. A posição em si não é enviada ao servidor; mas quando
       vira a coordenada de um mercado novo/sem coordenada, essa
       coordenada do mercado sincroniza com a família via Supabase —
       marcar como "compartilhado com terceiros: não" continua correto
       porque fica dentro da família, mas o campo de finalidade deve
       citar "funcionalidade do app", não só "personalização")
     - Compartilhamento com terceiros: NÃO
     - Dados criptografados em trânsito: SIM
     - Usuário pode pedir exclusão: SIM (no app)
4. **Ficha da loja**:
   - Nome: `Lista Fácil — Compras em Família` (até 30 chars)
   - Descrição curta (80): "Lista de compras em família: sincronização em
     tempo real, preços e lembretes."
   - Descrição longa: usar a seção "O que o app faz" da about.html +
     missão/valores
   - Ícone 512×512: exportar de `assets/icon/icon_v2.png` (já é 1024 — o
     console redimensiona ou use o arquivo direto)
   - Feature graphic 1024×500 (peça ao Claude para gerar)
   - Screenshots: mínimo 2 (tire do celular: home com listas, Modo Mercado,
     comparador de preços, relatório)
5. **Teste interno** primeiro: Testes → Teste interno → enviar o `.aab` →
   adicionar seu e-mail e o da esposa como testadores → testar via link.
6. Depois: **Produção** → enviar para revisão (1-7 dias).

## Atualizações futuras

1. Incrementar `version:` no pubspec (ex.: `1.0.1+2` — o `+N` SEMPRE aumenta)
2. `flutter build appbundle --release`
3. Play Console → criar nova versão → subir o .aab

## Pendências pré-loja (conferir)

- [ ] Edge Function `delete-account` publicada (JWT ON)
- [ ] Confirm email reativado no Supabase
- [ ] Secret key do Supabase rotacionada (vazou no desenvolvimento)
- [ ] Sentry DSN configurado (opcional, recomendado)
- [ ] Teste real com 2 contas/aparelhos
