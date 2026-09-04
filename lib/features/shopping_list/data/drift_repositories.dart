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
  Stream<List<ShoppingList>> watchArchived() =>
      _db.shoppingListDao.watchArchivedLists();

  @override
  Future<void> archiveOldCompleted({
    Duration age = const Duration(hours: 24),
  }) async {
    final old = await _db.shoppingListDao
        .getOldCompleted(DateTime.now().subtract(age));
    for (final list in old) {
      await setStatus(list.id, ListStatus.archived);
    }
  }

  @override
  Future<void> completeList(
    String id, {
    String? storeName,
    double? lat,
    double? lng,
  }) async {
    final list = await _db.shoppingListDao.getList(id);
    // Reaberta para correção (já tinha completedAt): só re-conclui,
    // sem duplicar estoque e histórico de preços.
    final isRecompletion = list?.completedAt != null;
    final items = await _db.shoppingListDao.getItems(id);
    final now = DateTime.now();
    await _db.transaction(() async {
      String? storeId;
      if (storeName != null && storeName.isNotEmpty) {
        // Reusa o mercado pelo nome em vez de deixar cada compra criar um
        // texto solto novo — é o que evita o dado sujo de "Atacadão",
        // "atacadão" e "Atacadão " virarem três mercados diferentes.
        // lat/lng completam a coordenada se o mercado ainda não tinha.
        storeId = (await _db.storeDao.findOrCreateByName(
          storeName,
          lat: lat,
          lng: lng,
        ))
            .id;
        await _db.shoppingListDao.updateList(
          id,
          ShoppingListsCompanion(
            storeName: Value(storeName),
            storeId: Value(storeId),
            updatedAt: Value(now),
            isDirty: const Value(true),
          ),
        );
      }
      for (final item in items) {
        if (!item.isChecked || isRecompletion) continue;
        // Histórico de preços (comparador/relatórios/sugestões).
        if (item.unitPrice != null && item.unitPrice! > 0) {
          await _db.shoppingListDao.insertPriceRecord(
            PriceRecordsCompanion.insert(
              id: _uuid.v4(),
              productId: item.productId,
              price: item.unitPrice!,
              storeName: Value(
                (storeName != null && storeName.isNotEmpty)
                    ? storeName
                    : null,
              ),
              storeId: Value(storeId),
              date: now,
              updatedAt: Value(now),
            ),
          );
        }
        // Entrada no estoque doméstico.
        await _addStock(item.productId, item.quantity, now);
      }
      await setStatus(id, ListStatus.done);
    });
  }

  @override
  Future<List<String>> recentStores() => _db.shoppingListDao.recentStores();

  @override
  Future<List<Store>> allStores() => _db.storeDao.getAll();

  Future<void> _addStock(
    String productId,
    double quantity,
    DateTime now,
  ) async {
    final existing = await _db.inventoryDao.byProduct(productId);
    if (existing != null) {
      await _db.inventoryDao.updateItem(
        existing.id,
        InventoryItemsCompanion(
          quantity: Value(existing.quantity + quantity),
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
          updatedAt: now,
        ),
      );
    }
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
    String? barcode,
    String? brand,
    double? packageQuantity,
    String? packageUnit,
    double? unitPrice,
    bool checked = false,
  }) async {
    final resolvedProductId = productId ??
        (await _db.productDao.getOrCreate(
          name: productName,
          categoryId: categoryId,
          barcode: barcode,
          brand: brand,
          packageQuantity: packageQuantity,
          packageUnit: packageUnit,
        ))
            .id;
    final now = DateTime.now();
    await _db.shoppingListDao.insertItem(
      ListItemsCompanion.insert(
        id: _uuid.v4(),
        listId: listId,
        productId: resolvedProductId,
        quantity: Value(quantity),
        unitPrice: Value(unitPrice),
        isChecked: Value(checked),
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
    double? quantity,
  }) =>
      _db.shoppingListDao.updateItem(
        itemId,
        ListItemsCompanion(
          isChecked: Value(checked),
          unitPrice:
              unitPrice != null ? Value(unitPrice) : const Value.absent(),
          quantity: quantity != null ? Value(quantity) : const Value.absent(),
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

  @override
  Future<List<PriceRecord>> priceHistory(String productId) =>
      _db.productDao.priceHistory(productId);

  @override
  Future<Product?> byBarcode(String barcode) =>
      _db.productDao.byBarcode(barcode);

  @override
  Future<List<StorePriceStats>> storePriceStats(String productId) =>
      _db.productDao.storePriceStats(productId);

  @override
  Future<Product> getOrCreateProduct({
    required String name,
    String? categoryId,
  }) =>
      _db.productDao.getOrCreate(name: name, categoryId: categoryId);

  @override
  Future<Category> createCategory({
    required String name,
    String icon = '🏷️',
  }) =>
      _db.productDao.createCategory(name: name, icon: icon);

  @override
  Future<Category> findOrCreateCategoryByName({
    required String name,
    String icon = '🏷️',
  }) =>
      _db.productDao.findOrCreateCategoryByName(name, icon: icon);

  @override
  Future<void> updateProduct(
    String id, {
    String? brand,
    String? notes,
    String? photoPath,
  }) =>
      _db.productDao.updateProduct(
        id,
        ProductsCompanion(
          brand: Value(brand),
          notes: Value(notes),
          photoPath:
              photoPath != null ? Value(photoPath) : const Value.absent(),
          updatedAt: Value(DateTime.now()),
          isDirty: const Value(true),
        ),
      );
}
