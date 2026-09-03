import 'package:drift/drift.dart';

enum ListStatus { planning, shopping, done, archived }

/// Categorias com IDs CANÔNICOS (fixos): todos os dispositivos da família
/// compartilham os mesmos ids — essencial para a sincronização.
/// (id, nome, ícone, ordem do corredor)
const kSeedCategories = <(String, String, String, int)>[
  ('c1000000-0000-4000-8000-000000000001', 'Hortifruti', '🥬', 1),
  ('c1000000-0000-4000-8000-000000000002', 'Padaria', '🥖', 2),
  ('c1000000-0000-4000-8000-000000000003', 'Açougue', '🥩', 3),
  ('c1000000-0000-4000-8000-000000000004', 'Laticínios', '🥛', 4),
  ('c1000000-0000-4000-8000-000000000005', 'Mercearia', '🌾', 5),
  ('c1000000-0000-4000-8000-000000000006', 'Congelados', '🧊', 6),
  ('c1000000-0000-4000-8000-000000000007', 'Bebidas', '🥤', 7),
  ('c1000000-0000-4000-8000-000000000008', 'Limpeza', '🧴', 8),
  ('c1000000-0000-4000-8000-000000000009', 'Higiene', '🧼', 9),
  ('c1000000-0000-4000-8000-000000000010', 'Frios e embutidos', '🧀', 10),
  ('c1000000-0000-4000-8000-000000000011', 'Doces e snacks', '🍫', 11),
  ('c1000000-0000-4000-8000-000000000012', 'Farmácia', '💊', 12),
  ('c1000000-0000-4000-8000-000000000013', 'Pet', '🐾', 13),
  ('c1000000-0000-4000-8000-000000000014', 'Bebê', '🍼', 14),
  ('c1000000-0000-4000-8000-000000000015', 'Utilidades e bazar', '🧺', 15),
  ('c1000000-0000-4000-8000-000000000099', 'Outros', '🛒', 99),
];

/// Id canônico da categoria fallback ('Outros').
const kOtherCategoryId = 'c1000000-0000-4000-8000-000000000099';

/// Regras sync-ready (ver CLAUDE.md):
/// - id = UUID v4 (String)
/// - toda escrita atualiza updatedAt e seta isDirty
/// - deleção = soft delete via deletedAt

@DataClassName('Category')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text().withDefault(const Constant('🛒'))();

  /// Ordem do percurso no mercado (Modo Mercado).
  IntColumn get aisleOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('Product')
class Products extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get brand => text().nullable()();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get photoPath => text().nullable()();
  TextColumn get barcode => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get defaultUnit => text().withDefault(const Constant('un'))();

  /// Tamanho da embalagem, normalizado para a unidade base (g ou ml) —
  /// vem da Open Food Facts ao escanear. Null = tamanho desconhecido
  /// (produto cadastrado manualmente, ou a base não informou).
  RealColumn get packageQuantity => real().nullable()();

  /// 'g' ou 'ml'. Junto com packageQuantity dá o preço por kg/L.
  TextColumn get packageUnit => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mercado como entidade — não mais só um nome digitado. Guarda o que dá
/// pra saber sobre ele; nem todo campo vem preenchido de imediato (CNPJ e
/// lat/lng chegam quando o app detecta o mercado pela localização).
@DataClassName('Store')
class Stores extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get chain => text().nullable()(); // rede (ex.: "Atacadão")
  TextColumn get address => text().nullable()();
  TextColumn get cnpj => text().nullable()();
  RealColumn get lat => real().nullable()();
  RealColumn get lng => real().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ShoppingList')
class ShoppingLists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Valor previsto da compra (orçamento da lista).
  RealColumn get budget => real().nullable()();

  /// Mercado onde a compra foi feita (perguntado ao concluir).
  /// storeName é o texto digitado (mantido para compras antigas); storeId
  /// referencia o mercado real quando ele foi identificado/criado.
  TextColumn get storeName => text().nullable()();
  TextColumn get storeId => text().nullable().references(Stores, #id)();
  IntColumn get status => intEnum<ListStatus>()
      .withDefault(Constant(ListStatus.planning.index))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ListItem')
class ListItems extends Table {
  TextColumn get id => text()();
  TextColumn get listId => text().references(ShoppingLists, #id)();
  TextColumn get productId => text().references(Products, #id)();
  RealColumn get quantity => real().withDefault(const Constant(1))();

  /// Preço unitário informado no mercado.
  RealColumn get unitPrice => real().nullable()();
  BoolColumn get isChecked => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Estoque doméstico (feature Sprint 2 — tabela já criada no schema v1).
@DataClassName('InventoryItem')
class InventoryItems extends Table {
  TextColumn get id => text()();
  TextColumn get productId => text().references(Products, #id)();
  RealColumn get quantity => real().withDefault(const Constant(0))();
  RealColumn get minQuantity => real().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Histórico de preços — alimenta comparador, relatórios e sugestões.
@DataClassName('PriceRecord')
class PriceRecords extends Table {
  TextColumn get id => text()();
  TextColumn get productId => text().references(Products, #id)();
  RealColumn get price => real()();
  TextColumn get storeName => text().nullable()();
  TextColumn get storeId => text().nullable().references(Stores, #id)();

  /// Data DA COMPRA (dado de negócio, pode ser retroativa).
  DateTimeColumn get date => dateTime()();

  /// Quando o registro foi criado/alterado — cursor do sync.
  /// Separado de [date] de propósito: usar a data da compra como cursor
  /// fazia lançamento retroativo nunca descer nos outros aparelhos.
  /// Null = registro anterior ao schema v8 (perde para o servidor).
  DateTimeColumn get updatedAt => dateTime().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Lembretes manuais de compra. Sincronizam as DEFINIÇÕES (título, data,
/// repetição, enabled) via protocolo próprio em SyncService — o servidor
/// é quem decide o estado de disparo (cron desativa únicos e avança
/// recorrentes); ver comentário em `_push` sobre a regra de last-write-wins.
@DataClassName('Reminder')
class Reminders extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();

  /// Próxima notificação.
  DateTimeColumn get nextDate => dateTime()();

  /// Repetição em dias (null = uma única vez).
  IntColumn get repeatDays => integer().nullable()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();

  /// Última alteração — decide quem vence no sync (servidor dispara/avança;
  /// app edita). Null = registro antigo (perde para o servidor).
  DateTimeColumn get updatedAt => dateTime().nullable()();

  /// Soft delete: a exclusão precisa viajar como tombstone. Antes o sync
  /// apagava do servidor tudo que não estivesse no banco local — o que
  /// zerava os lembretes de quem tinha acabado de reinstalar o app.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Orçamento mensal global (Sprint 2).
@DataClassName('MonthlyBudget')
class MonthlyBudgets extends Table {
  TextColumn get id => text()();
  IntColumn get year => integer()();
  IntColumn get month => integer()();
  RealColumn get limitValue => real()();

  /// Necessário para o last-write-wins: sem isto o pull sobrescrevia o
  /// valor local incondicionalmente e ainda limpava o isDirty.
  /// Null = registro anterior ao schema v8 (perde para o servidor).
  DateTimeColumn get updatedAt => dateTime().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}
