# CLAUDE.md — Guia do projeto CompraFacil

App Flutter de lista de compras com controle de gastos, estoque doméstico e (futuro) sincronização familiar. MVP: Android, 100% offline/local. Plano completo em `../PLANO_COMPRAFACIL.md`.

## Comandos

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # gera código do Drift (*.g.dart)
flutter run                                                # rodar no device/emulador
flutter test
flutter analyze
```

O CI (`.github/workflows/ci.yml`) roda `analyze` + `test` e confere se os
`*.g.dart` estão atualizados a cada push. A versão do Flutter é fixa lá
(3.47.1) de propósito — o auto-update já quebrou o codegen em silêncio.

Após editar qualquer arquivo em `lib/core/database/`, rode o build_runner novamente.

`pubspec.yaml` tem `dependency_overrides` (build_runner/drift/drift_dev/sqlite3) para acompanhar o Flutter stable mais recente — sem eles o `pub get` resolve um `analyzer` incompatível com o `source_gen` do `drift_dev` antigo e o build_runner quebra. Se atualizar o Flutter e algo parar de gerar, revise essas versões antes de mexer no schema.

## Stack

- Flutter stable + Material 3 | UI em pt-BR, código em inglês
- **Riverpod 3** — providers manuais (sem codegen por enquanto); NÃO usar StateProvider/StateNotifier (legacy)
- **Drift** (SQLite) — banco local reativo; DAOs com `watch()` retornam Streams
- **GoRouter** — rotas em `lib/core/router/app_router.dart`
- intl (R$/datas), uuid, share_plus, shared_preferences

## Regras de arquitetura (NÃO violar)

1. **IDs sempre UUID v4 (String)** — nunca autoincremento. Preparação para sync multi-dispositivo.
2. **Toda escrita atualiza `updatedAt` e seta `isDirty = true`** — base do sync (last-write-wins).
3. **Deleção é sempre soft delete** (`deletedAt`) — nunca DELETE físico em entidades sincronizáveis.

> As regras 2 e 3 são verificadas por `test/sync_contract_test.dart`: toda
> tabela precisa declarar ali como participa do sync, e o schema tem que
> bater com a declaração. Quatro tabelas já entraram no sync sem essas
> colunas e cada uma virou uma forma diferente de perder dados — o teste
> existe para não haver uma quinta. A regra de desempate mora em
> `core/sync/lww.dart` (uma só, testada) em vez de reescrita em cada
> `_apply*`.
4. **UI nunca acessa DAO/banco diretamente** — sempre via interface de repositório (`features/*/domain/`). Quando o backend chegar (Sprint 3, Supabase ou Firebase + login Google), trocamos só a implementação em `data/`.
5. **`Product` (catálogo) ≠ `ListItem` (item numa lista)** — não misturar. Histórico de preços vai em `PriceRecord`.

## Estrutura

```text
lib/
├── core/
│   ├── backup/         # export/import JSON
│   ├── config/         # env.dart (gitignored, chaves) + env.example.dart
│   ├── database/        # tables.dart, app_database.dart, daos/, models.dart
│   ├── legal/           # textos de termos/privacidade
│   ├── notifications/   # flutter_local_notifications (lembretes)
│   ├── pix/             # gerador de PIX Copia e Cola (tela "ajude o dev")
│   ├── push/             # Firebase Cloud Messaging (push com app fechado)
│   ├── router/
│   ├── sync/             # SyncService: push/pull/realtime com Supabase
│   ├── theme/
│   ├── utils/            # formatCurrency etc.
│   ├── widget/           # atualização do widget de tela inicial (home_widget)
│   └── widgets/          # widgets de UI compartilhados (ex.: error_view)
├── features/
│   ├── auth/             # login e-mail/senha (Supabase)
│   ├── budget/
│   ├── family/           # família com convite + sync (Sprint 3)
│   ├── home/
│   ├── inventory/
│   ├── onboarding/
│   ├── prices/           # comparador de preços
│   ├── profile/
│   ├── reminders/
│   ├── reports/
│   ├── scanner/          # leitor de código de barras + Open Food Facts
│   ├── shopping_list/
│   │   ├── domain/       # interfaces de repositório + tipos compostos
│   │   ├── data/         # implementações Drift
│   │   └── presentation/ # screens/, widgets/, providers.dart
│   ├── support/          # tela de suporte/ajuda
│   └── voice/            # comando de voz para adicionar itens
└── main.dart
```

Cada feature segue o mesmo padrão domain/data/presentation (nem toda feature precisa das três camadas — ex.: `onboarding`, `scanner` e `voice` não têm domain/data próprios).

## Estado atual (Sprint 3 em andamento)

- [x] Supabase: auth e-mail/senha (`/login`), modo offline, família com convite (`/family`), remover conta
- [x] SyncService (`core/sync/`): push isDirty → pull updatedAt (last-write-wins) → realtime; timer 30s; ícone de nuvem na home
- [x] Schema local v2: categorias com ids canônicos (`kSeedCategories`), isDirty em todas as tabelas sincronizáveis
- [x] `env.dart` (gitignored) tem as chaves; schema remoto em `supabase/schema.sql`
- [x] Fotos sincronizam via Storage (upload no push, download no pull)
- [x] Comparador de preços: mercado ao concluir, histórico na ficha, relatórios por mercado/top produtos/evolução
- [x] Lembretes (`/reminders`): manuais com notificação agendada + preditivos com toggle (flutter_local_notifications; tabela local — definições sincronizam via protocolo próprio no `SyncService`, estado de disparo é decidido pelo servidor)
- [x] Android rodando: desugaring, permissões (POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM), NDK 27, sync PC↔celular validado
- [x] UI mobile: NavigationBar inferior (Listas/Estoque/Orçamento/Resumo), tema M3 polido, olho na senha
- [x] Leitor de código de barras (`/scanner`, mobile_scanner) com consulta de preço/produto via Open Food Facts
- [x] Comando de voz para adicionar itens à lista (`speech_to_text` + `voice_parser.dart`)
- [x] Push via FCM (`core/push/`) para notificação com o app fechado, em qualquer aparelho
- [x] Widget de tela inicial (`core/widget/`, home_widget) com a lista ativa
- [x] Tela "Ajude o desenvolvedor" com PIX Copia e Cola + QR Code (`core/pix/`)
- [x] Onboarding, perfil e suporte (`features/onboarding`, `features/profile`, `features/support`)
- [ ] Login Google (requer Google Cloud Console) + teste com 2 contas

### Sprint 2 (concluído)

- [x] Estoque doméstico (`/inventory`): entrada automática ao concluir compra, +/- manual, mínimo configurável, "acabando" → adicionar à próxima lista
- [x] Orçamento mensal (`/budget`): limite por mês, gasto real (compras concluídas), alertas in-app 80/90/100%
- [x] Ficha do produto (toque no avatar do item): foto (image_picker), marca, observações
- [x] Relatório por categoria (`/reports`) com navegação por mês
- [x] Backup JSON (menu ⋮ na home) + restauração (Perfil → restaurar backup)
- Próximo: Sprint 3 (sincronização familiar + login Google) — ver `docs/ARQUITETURA.md`

### Sprint 1 (concluído)

- [x] Estrutura, tema claro/escuro, rotas
- [x] Banco Drift completo (schema v1 com todas as tabelas, inclusive Sprint 2)
- [x] CRUD de listas, itens, marcar comprado com preço
- [x] Totalizador previsto vs. gasto + barra de progresso
- [x] Autocomplete de produtos por histórico
- [x] Compartilhar lista como texto, duplicar lista
- [x] Modo Mercado (rota `/list/:id/shopping`), undo ao excluir
- [x] Concluir compra grava PriceRecord; último preço pré-preenche o dialog
- [ ] Notificações, orçamento mensal, estoque, fotos → ver `docs/ROADMAP.md`

## ⚠ Xiaomi/MIUI — notificações agendadas

Desinstalar o app ZERA: permissão de notificação, alarme exato, Início
automático e config de bateria. Após reinstalar, refazer:
Configurações → Apps → Lista Fácil → Início automático ON + Bateria sem
restrições. Conferir em Lembretes → Diagnóstico. Solução definitiva: push
FCM (docs/FCM_PUSH.md).

## Convenções

- Commits: conventional commits (`feat:`, `fix:`, `refactor:`...)
- Telas: `*_screen.dart`; widgets reutilizáveis em `widgets/`
- Dinheiro: `double` por enquanto (migrar p/ centavos int se precisar de precisão)
- Categorias semeadas no `onCreate` do banco com `aisleOrder` (ordem de corredor p/ Modo Mercado)
