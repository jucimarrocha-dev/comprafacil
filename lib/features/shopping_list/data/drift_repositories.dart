import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';
import '../domain/shopping_list_repository.dart';

const _uuid = Uuid();

class DriftShoppingListRepository implements ShoppingListRepository {
  DriftShoppingListRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<ShoppingList>> watchLists() => _db.shoppingListDao.watchLists();

  @override
  Stream<ShoppingList?> watchList(String id) =>
      _db.shoppingListDao.watchList(id);

  @override
  Stream<List<ItemWithProduct>> watchItems(String listId) =>
      _db.shoppingListDao.watchItems(listId);

  @override
  Future<String> createList({required String name, double? budget}) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await _db.shoppingListDao.insertList(
      ShoppingListsCompanion.insert(
        id: id,
        name: name,
        budget: Value(budget),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  @override
  Future<void> updateListInfo(String id, {String? name, double? budget}) =>
      _db.shoppingListDao.updateList(
        id,
        ShoppingListsCompanion(
          name: name != null ? Value(name) : const Value.absent(),
          budget: Value(budget),
          updatedAt: Value(DateTime.now()),
          isDirty: const Value(true),
        ),
      );

  @override
  Future<void> setStatus(String id, ListStatus status) =>
      _db.shoppingListDao.updateList(
        id,
        ShoppingListsCompanion(
          status: Value(status),
          completedAt: status == ListStatus.done
              ? Value(DateTime.now())
              : const Value.absent(),
          updatedAt: Value(DateTime.now()),
          isDirty: const Value(true),
        ),
      );

  @override
  Future<void> deleteList(String id) => _db.shoppingListDao.updateList(
        id,
        ShoppingListsCompanion(
          deletedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
          isDirty: const Value(true),
        ),
      );

  @override
  Future<void> completeList(String id) async {
    final items = await _db.shoppingListDao.getItems(id);
    final now = DateTime.now();
    await _db.transaction(() async {
      for (final item in items) {
        if (item.isChecked && item.unitPrice != null && item.unitPrice! > 0) {
          await _db.shoppingListDao.insertPriceRecord(
            PriceRecordsCompanion.insert(
              id: _uuid.v4(),
              productId: item.productId,
              price: item.unitPrice!,
              date: now,
            ),
          );
        }
      }
      await setStatus(id, ListStatus.done);
    });
  }

  @override
  Future<String> duplicateList(String id) async {
    final source = await _db.shoppingListDao.getList(id);
    if (source == null) throw StateError('Lista não encontrada: $id');
    final items = await _db.shoppingListDao.getItems(id);

    final newId = _uuid.v4();
    final now = DateTime.now();
    await _db.transaction(() async {
      await _db.shoppingListDao.insertList(
        ShoppingListsCompanion.insert(
          id: newId,
          name: '${source.name} (cópia)',
          budget: Value(source.budget),
          createdAt: now,
          updatedAt: now,
        ),
      );
      for (final item in items) {
        await _db.shoppingListDao.insertItem(
          ListItemsCompanion.insert(
            id: _uuid.v4(),
            listId: newId,
            productId: item.productId,
            quantity: Value(item.quantity),
            note: Value(item.note),
            sortOrder: Value(item.sortOrder),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    });
    return newId;
  }

  @override
  Future<void> addItem({
    required String listId,
    required String productName,
    String? productId,
    String? categoryId,
    double quantity = 1,
    String? note,
  }) async {
    final resolvedProductId = productId ??
        (await _db.productDao.getOrCreate(
          name: productName,
          categoryId: categoryId,
        ))
            .id;
    final now = DateTime.now();
    await _db.shoppingListDao.insertItem(
      ListItemsCompanion.insert(
        id: _uuid.v4(),
        listId: listId,
        productId: resolvedProductId,
        quantity: Value(quantity),
        note: Value(note),
        sortOrder: Value(now.millisecondsSinceEpoch ~/ 1000),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<void> toggleItem(
    String itemId, {
    required bool checked,
    double? unitPrice,
  }) =>
      _db.shoppingListDao.updateItem(
        itemId,
        ListItemsCompanion(
          isChecked: Value(checked),
          unitPrice:
              unitPrice != null ? Value(unitPrice) : const Value.absent(),
          updatedAt: Value(DateTime.now()),
          isDirty: const Value(true),
        ),
      );

  @override
  Future<void> removeItem(String itemId) => _db.shoppingListDao.updateItem(
        itemId,
        ListItemsCompanion(
          deletedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
          isDirty: const Value(true),
        ),
      );

  @override
  Future<void> restoreItem(String itemId) => _db.shoppingListDao.updateItem(
        itemId,
        ListItemsCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(DateTime.now()),
          isDirty: const Value(true),
        ),
      );
}

class DriftProductRepository implements ProductRepository {
  DriftProductRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Category>> watchCategories() => _db.productDao.watchCategories();

  @override
  Future<List<Product>> search(String query) => _db.productDao.search(query);

  @override
  Future<double?> lastPrice(String productId) =>
      _db.productDao.lastPrice(productId);
}
