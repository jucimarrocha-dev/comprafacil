# Roadmap

Detalhes completos: `../../PLANO_COMPRAFACIL.md`

## Sprint 1 — Fundação + Lista funcional ◐ em andamento

- [x] Projeto, lints, tema claro/escuro M3, GoRouter
- [x] Banco Drift schema v1 (todas as tabelas) + categorias semeadas
- [x] CRUD de listas (criar, renomear, duplicar, excluir)
- [x] Itens: adicionar com autocomplete, quantidade, categoria, observação
- [x] Marcar comprado com registro de preço
- [x] Totalizador previsto vs. gasto + barra de progresso
- [x] Compartilhar lista como texto (WhatsApp)
- [x] Modo Mercado (tela simplificada, agrupada por corredor, fonte grande)
- [x] Undo ao excluir (snackbar 5s com Desfazer)
- [x] Pré-preencher preço com último preço pago
- [x] Concluir compra → grava PriceRecord (antecipado do Sprint 2)
- [x] Testes de unidade dos repositórios (`test/` — lista/compra, orçamento, lembretes)

## Sprint 2 — Orçamento, Estoque e Fotos ✔ concluído

- [x] Orçamento mensal + alertas 80/90/100% (in-app; notificação local quando formos ao Android)
- [x] Concluir compra → gravar PriceRecord + atualizar estoque
- [x] Estoque com mínimo → "acabando" → adicionar à próxima lista
- [x] Fotos de produto (image_picker com compressão; ficha com marca e observações)
- [x] Gasto por categoria no mês (barras nativas em `/reports`; fl_chart adiado p/ Sprint 5)
- [x] Export/backup JSON (menu ⋮ na home; importação fica p/ depois)

## Sprint 3 — Sincronização familiar ◐ em andamento

- [x] Backend: Supabase (projeto criado; schema em `supabase/schema.sql`)
- [x] Auth e-mail/senha + modo offline ("usar sem conta")
- [x] Família com código de convite (criar/entrar, tela `/family`)
- [x] Sync engine: push isDirty / pull updatedAt (LWW) / realtime / a cada 30s
- [x] Migração v2: ids canônicos de categorias + isDirty em price_records e monthly_budgets
- [x] Fotos: upload no push + download no pull (bucket `product-photos`)
- [ ] **Fase final (celular)**: login Google + notificações locais + teste em 2 aparelhos

## Sprint 4 — Inteligência ◐ parcial

- [x] Lembretes preditivos por histórico (toggle on/off, máx. 1 notificação/dia, sugestões com "adicionar à lista")
- [x] Lembretes manuais com notificação local (data/hora + recorrência; schema v4, locais ao dispositivo)
- [x] Código de barras: scanner com lanterna → produto conhecido ou Open Food Facts → preenche nome/marca, salva barcode
- [x] Lista por voz: mic na tela da lista → fala → preview dos itens com quantidades → inserir (speech_to_text pt-BR + parser próprio)
- [x] Visual moderno: Material You (dynamic color), gráfico fl_chart no Resumo, confete ao concluir 🎉
- [ ] Push via servidor (FCM) — PRÓXIMO: lembrete confiável em segundo plano + atividade da família
- [ ] 📌 FUTURO COMBINADO: OCR de nota fiscal via Claude API (foto do cupom → itens/preços; requer chave em console.anthropic.com, ~centavos/nota; alimenta comparador comunitário)
- [ ] Reconhecimento por foto / receitas pelo estoque

## Dia a dia (feedback de uso real) ✔

- [x] Lista inteligente ✨: 1 toque monta a lista (estoque baixo + preditivos)
- [x] Custo estimado da lista pelos últimos preços
- [x] Quantidade ajustável no dialog de preço (decisão na gôndola)
- [x] Aviso de item duplicado ao adicionar
- [x] Arquivamento: concluídas → Histórico (auto 24h ou manual)
- [x] Widget de tela inicial Android (lista ativa, toque abre o app)
- [x] FABs translúcidos, dropdown de categoria com rolagem, excluir no estoque

## Sprint 5 — Análise ◐ antecipado (testável no PC)

- [x] Mercado da compra: dialog ao concluir + schema v3 (`store_name`, migração remota em `supabase/migrations/002_store_name.sql`)
- [x] Histórico de preços na ficha do produto (menor preço destacado ⭐)
- [x] Aba Preços: comparador por produto (família + comunidade)
- [x] Preços comunitários anônimos (`community_prices`, migração 003; publicados no sync para produtos com barcode + mercado)
- [x] Relatórios: por mercado, top produtos, evolução 6 meses
- [ ] Receitas pelo estoque
