import 'package:drift/drift.dart';

import '../app_database.dart';
import '../models.dart';
import '../tables.dart';

part 'inventory_dao.g.dart';

@DriftAccessor(tables: [InventoryItems, Products, Categories])
class InventoryDao extends DatabaseAccessor<AppDatabase>
    with _$InventoryDaoMixin {
  InventoryDao(super.db);

  Stream<List<InventoryWithProduct>> watchInventory() {
    final query = select(inventoryItems).join([
      innerJoin(products, products.id.equalsExp(inventoryItems.productId)),
      leftOuterJoin(categories, categories.id.equalsExp(products.categoryId)),
    ])
      ..where(products.deletedAt.isNull() & inventoryItems.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.asc(categories.aisleOrder),
        OrderingTerm.asc(products.name),
      ]);

    return query.watch().map(
          (rows) => rows
              .map(
                (row) => InventoryWithProduct(
                  item: row.readTable(inventoryItems),
                  product: row.readTable(products),
                  category: row.readTableOrNull(categories),
                ),
              )
              .toList(),
        );
  }

  Future<InventoryItem?> byId(String id) => (select(inventoryItems)
        ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
      .getSingleOrNull();

  Future<InventoryItem?> byProduct(String productId) => (select(inventoryItems)
        ..where((t) => t.productId.equals(productId) & t.deletedAt.isNull()))
      .getSingleOrNull();

  Future<void> insertItem(InventoryItemsCompanion entry) =>
      into(inventoryItems).insert(entry);

  Future<void> updateItem(String id, InventoryItemsCompanion changes) =>
      (update(inventoryItems)..where((t) => t.id.equals(id))).write(changes);

  /// Soft delete: marca `deletedAt` + `isDirty` para a exclusão propagar
  /// pelo sync, em vez de um DELETE físico (que nunca subia e fazia o
  /// item ressuscitar no próximo pull).
  Future<void> deleteItem(String id) {
    final now = DateTime.now();
    return (update(inventoryItems)..where((t) => t.id.equals(id))).write(
      InventoryItemsCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        isDirty: const Value(true),
      ),
    );
  }
}
