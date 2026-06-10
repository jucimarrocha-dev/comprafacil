import 'package:drift/drift.dart';

import '../app_database.dart';
import '../models.dart';
import '../tables.dart';

part 'shopping_list_dao.g.dart';

@DriftAccessor(
  tables: [ShoppingLists, ListItems, Products, Categories, PriceRecords],
)
class ShoppingListDao extends DatabaseAccessor<AppDatabase>
    with _$ShoppingListDaoMixin {
  ShoppingListDao(super.db);

  // ---------- Listas ----------

  Stream<List<ShoppingList>> watchLists() => (select(shoppingLists)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();

  Stream<ShoppingList?> watchList(String id) =>
      (select(shoppingLists)..where((t) => t.id.equals(id)))
          .watchSingleOrNull();

  Future<ShoppingList?> getList(String id) =>
      (select(shoppingLists)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> insertList(ShoppingListsCompanion entry) =>
      into(shoppingLists).insert(entry);

  Future<void> updateList(String id, ShoppingListsCompanion changes) =>
      (update(shoppingLists)..where((t) => t.id.equals(id))).write(changes);

  // ---------- Itens ----------

  Stream<List<ItemWithProduct>> watchItems(String listId) {
    final query = (select(listItems)
          ..where((t) => t.listId.equals(listId) & t.deletedAt.isNull()))
        .join([
      innerJoin(products, products.id.equalsExp(listItems.productId)),
      leftOuterJoin(categories, categories.id.equalsExp(products.categoryId)),
    ])
      ..orderBy([
        OrderingTerm.asc(categories.aisleOrder),
        OrderingTerm.asc(listItems.sortOrder),
      ]);

    return query.watch().map(
          (rows) => rows
              .map(
                (row) => ItemWithProduct(
                  item: row.readTable(listItems),
                  product: row.readTable(products),
                  category: row.readTableOrNull(categories),
                ),
              )
              .toList(),
        );
  }

  Future<List<ListItem>> getItems(String listId) => (select(listItems)
        ..where((t) => t.listId.equals(listId) & t.deletedAt.isNull()))
      .get();

  Future<void> insertItem(ListItemsCompanion entry) =>
      into(listItems).insert(entry);

  Future<void> updateItem(String id, ListItemsCompanion changes) =>
      (update(listItems)..where((t) => t.id.equals(id))).write(changes);

  // ---------- Histórico de preços ----------

  Future<void> insertPriceRecord(PriceRecordsCompanion entry) =>
      into(priceRecords).insert(entry);
}
