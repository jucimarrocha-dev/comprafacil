# Arquitetura

Clean Architecture pragmática, feature-first, offline-first.

## Camadas

```text
presentation (Widgets + Riverpod providers)
      ↓ só conhece
domain (interfaces de repositório + tipos)
      ↑ implementado por
data (DriftXxxRepository → DAOs → SQLite)
```

- `core/database/` define o schema e DAOs (Drift). Os data classes gerados pelo Drift (`Product`, `ShoppingList`, `ListItem`, `Category`...) são usados como modelos de domínio — decisão pragmática; são classes de dados puras e o repositório continua sendo a única fronteira.
- Providers Riverpod expõem `Stream`s dos repositórios → UI reativa sem setState manual.

## Preparação para sincronização (Sprint 3)

O schema já nasce sync-ready:

| Mecanismo | Uso futuro |
|---|---|
| `id` UUID v4 | Sem colisão entre dispositivos |
| `updatedAt` | Resolução de conflito last-write-wins |
| `deletedAt` (soft delete) | Propagar deleções |
| `isDirty` | Fila de push: `WHERE isDirty = 1` |

### Plano do sync

1. Backend: Supabase (recomendado) ou Firebase — ambos com **login Google**.
2. Tabelas remotas espelham o schema local + coluna `family_id`.
3. Push: registros `isDirty` → upsert remoto → limpa flag.
4. Pull: `WHERE updatedAt > lastSyncAt` → upsert local se `updatedAt` remoto for maior.
5. Realtime: subscription nas mudanças da família → upsert local.
6. Implementação: novo `SyncedShoppingListRepository` (decorator sobre o Drift) + `SyncService`. **Nenhuma tela muda.**

## Fluxos principais

- **Adicionar item**: UI → `ShoppingListRepository.addItem(nome)` → `ProductDao.getOrCreate` (reusa produto do catálogo se nome já existe) → insere `ListItem`.
- **Marcar comprado**: dialog de preço → `toggleItem(checked, unitPrice)` → totalizador recalcula via Stream.
- **Concluir compra** (futuro Sprint 2): gravar `PriceRecord` por item com preço + baixar/atualizar estoque.
