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
- [ ] Testes de unidade dos repositórios

## Sprint 2 — Orçamento, Estoque e Fotos ✔ concluído

- [x] Orçamento mensal + alertas 80/90/100% (in-app; notificação local quando formos ao Android)
- [x] Concluir compra → gravar PriceRecord + atualizar estoque
- [x] Estoque com mínimo → "acabando" → adicionar à próxima lista
- [x] Fotos de produto (image_picker com compressão; ficha com marca e observações)
- [x] Gasto por categoria no mês (barras nativas em `/reports`; fl_chart adiado p/ Sprint 5)
- [x] Export/backup JSON (menu ⋮ na home; importação fica p/ depois)

## Sprint 3 — Sincronização familiar

- [ ] Decidir backend (Supabase recomendado) + **login Google**
- [ ] Grupo familiar com convite por link
- [ ] Sync engine (push isDirty / pull updatedAt / realtime)
- [ ] Upload de fotos

## Sprint 4 — Inteligência

- [ ] Código de barras (mobile_scanner + Open Food Facts)
- [ ] Lembretes preditivos por histórico
- [ ] Reconhecimento por foto / OCR de nota fiscal / lista por voz

## Sprint 5 — Análise

- [ ] Comparador de preços por mercado
- [ ] Relatórios avançados
- [ ] Receitas pelo estoque
