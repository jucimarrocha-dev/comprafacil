import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';
import '../domain/inventory_repository.dart';

const _uuid = Uuid();

class DriftInventoryRepository implements InventoryRepository {
  DriftInventoryRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<InventoryWithProduct>> watchInventory() =>
      _db.inventoryDao.watchInventory();

  @override
  Future<void> adjustQuantity(String inventoryItemId, double delta) async {
    final item = await _db.inventoryDao.byId(inventoryItemId);
    if (item == null) return;
    final newQty = (item.quantity + delta).clamp(0.0, double.infinity);
    await _db.inventoryDao.updateItem(
      inventoryItemId,
      InventoryItemsCompanion(
        quantity: Value(newQty),
        updatedAt: Value(DateTime.now()),
        isDirty: const Value(true),
      ),
    );
  }

  @override
  Future<void> setMinQuantity(String inventoryItemId, double minQuantity) =>
      _db.inventoryDao.updateItem(
        inventoryItemId,
        InventoryItemsCompanion(
          minQuantity: Value(minQuantity),
          updatedAt: Value(DateTime.now()),
          isDirty: const Value(true),
        ),
      );

  @override
  Future<void> removeFromInventory(String inventoryItemId) =>
      _db.inventoryDao.deleteItem(inventoryItemId);

  @override
  Future<void> addStock(
    String productId,
    double quantity, {
    double? minQuantity,
  }) async {
    final existing = await _db.inventoryDao.byProduct(productId);
    final now = DateTime.now();
    if (existing != null) {
      await _db.inventoryDao.updateItem(
        existing.id,
        InventoryItemsCompanion(
          quantity: Value(existing.quantity + quantity),
          minQuantity:
              minQuantity != null ? Value(minQuantity) : const Value.absent(),
          updatedAt: Value(now),
          isDirty: const Value(true),
        ),
      );
    } else {
      await _db.inventoryDao.insertItem(
        InventoryItemsCompanion.insert(
          id: _uuid.v4(),
          productId: productId,
          quantity: Value(quantity),
          minQuantity:
              minQuantity != null ? Value(minQuantity) : const Value.absent(),
          updatedAt: now,
        ),
      );
    }
  }
}
