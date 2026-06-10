import 'package:drift/drift.dart';

enum ListStatus { planning, shopping, done, archived }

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
  DateTimeColumn get date => dateTime()();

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

  @override
  Set<Column> get primaryKey => {id};
}
