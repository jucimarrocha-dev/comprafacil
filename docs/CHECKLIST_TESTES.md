# Checklist de homologação — antes da Play Store

Teste com o APK **release** (assinado com a keystore de release, após o
SHA-1 estar no Google Cloud). Ideal: 2 celulares (você + esposa).

## 0. Infra (conferir antes de testar)

- [ ] Edge Function `delete-account` publicada (JWT ON)
- [ ] Edge Function `send-push` atualizada (versão com updated_at)
- [ ] Migrações 001-005 executadas no SQL Editor
- [ ] Confirm email REATIVADO no Supabase
- [ ] Secret key rotacionada
- [ ] SHA-1 de release adicionado no cliente Android do Google Cloud

## 1. Primeira impressão (instalação limpa)

- [ ] Ícone correto na gaveta (sem cantos brancos) e nome "Lista Fácil"
- [ ] Splash teal com o logo
- [ ] Onboarding aparece (3 telas, Pular funciona) — e NÃO aparece de novo
- [ ] Criar conta nova → recebe e-mail de confirmação → confirma → entra
- [ ] Login Google funciona (conta nova e existente)
- [ ] "Usar sem conta" funciona 100% offline

## 2. Família (o coração — teste a 2)

- [ ] Celular A cria família → código de convite aparece e copia
- [ ] Celular B entra com o código
- [ ] Lista criada em A aparece em B em segundos (realtime)
- [ ] B marca item → atualiza em A
- [ ] Push de atividade: A adiciona item com app de B FECHADO → push chega em B
- [ ] Foto de produto tirada em A aparece em B

## 3. Ciclo completo de compra

- [ ] Nova lista com valor previsto → estimativa aparece (após histórico)
- [ ] Adicionar: digitando (autocomplete), por voz, por código de barras
- [ ] Scanner: produto conhecido, produto da base OFF, produto desconhecido
- [ ] Item duplicado → aviso
- [ ] Nova categoria pelo ➕ (e cancelar não seleciona nada)
- [ ] Modo Mercado: tela não apaga, fonte grande, marcar com preço+qtd ajustável
- [ ] Vibração ao marcar; orçamento atualiza em tempo real
- [ ] Concluir → pergunta mercado → confete 🎉 → lista TRAVA na hora
- [ ] Reabrir (cadeado) → editar → concluir de novo → estoque NÃO duplica

## 4. Pós-compra

- [ ] Estoque: itens entraram; +/- funciona; deslizar exclui; adicionar manual
- [ ] "Acabando" → adicionar à próxima lista
- [ ] Lista inteligente ✨ monta com estoque baixo + sugestões
- [ ] Preços: comparador família + comunidade (produto escaneado)
- [ ] Orçamento mensal: gasto apareceu; alertas 80/90/100%
- [ ] Resumo: categorias, mercados, top produtos, gráfico 6 meses
- [ ] Arquivar manual + automático (24h) → Histórico somente leitura
- [ ] Exportar CSV abre no Excel com acentos corretos

## 5. Lembretes e notificações

- [ ] Lembrete único, app FECHADO → chega 1x via push → switch desliga
- [ ] Lembrete recorrente → dispara e data avança
- [ ] Sem duplicatas (uma notificação só por lembrete)
- [ ] Sugestões preditivas aparecem (3+ compras do produto) e toggle desliga

## 6. Conta, dados e recuperação

- [ ] Widget de tela inicial mostra a lista ativa e abre o app
- [ ] Exportar backup → Restaurar backup funciona
- [ ] Sair da conta → dados locais permanecem → logar de novo → sync ok
- [ ] EXCLUIR CONTA (use conta descartável!): some do Supabase
      (Auth, device_tokens, reminders; família solo apagada) e app volta ao login
- [ ] Política de privacidade e Termos abrem no app; URLs públicas renderizam

## 7. Estresse e cantos

- [ ] Modo avião: criar/editar tudo → religar rede → sincroniza sozinho
- [ ] Pull-to-refresh na home
- [ ] Erro de rede mostra tela amigável com "Tentar de novo"
- [ ] Lista com 50+ itens rola suave
- [ ] Tema escuro em TODAS as telas (e Material You muda com o wallpaper)
- [ ] Fonte grande do sistema não quebra layouts críticos
- [ ] Matar o app no meio de uma compra → reabrir → nada perdido

## Critério de aprovação

Tudo ✓ nos blocos 1, 2, 3, 5 e 6 = pronto para o teste interno da Play.
Itens do 7 com falha leve podem virar correção pós-lançamento.
