import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';

/// Fronteira entre UI e persistência.
/// No Sprint 3, uma implementação sincronizada (Supabase/Firebase + login
/// Google) substituirá a local sem nenhuma mudança nas telas.
abstract interface class ShoppingListRepository {
  Stream<List<ShoppingList>> watchLists();
  Stream<ShoppingList?> watchList(String id);
  Stream<List<ItemWithProduct>> watchItems(String listId);

  Future<String> createList({required String name, double? budget});
  Future<void> updateListInfo(String id, {String? name, double? budget});
  Future<void> setStatus(String id, ListStatus status);
  Future<void> deleteList(String id);
  Future<String> duplicateList(String id);

  /// Conclui a compra: marca como done e grava o histórico de preços
  /// (PriceRecord) dos itens comprados com preço informado.
  Future<void> completeList(String id);

  Future<void> addItem({
    required String listId,
    required String productName,
    String? productId,
    String? categoryId,
    double quantity,
    String? note,
  });
  Future<void> toggleItem(String itemId, {required bool checked, double? unitPrice});
  Future<void> removeItem(String itemId);

  /// Desfaz um removeItem (limpa o soft delete).
  Future<void> restoreItem(String itemId);
}

abstract interface class ProductRepository {
  Stream<List<Category>> watchCategories();
  Future<List<Product>> search(String query);
  Future<double?> lastPrice(String productId);

  /// Atualiza a ficha do produto. [photoPath] só é gravado se não for null.
  Future<void> updateProduct(
    String id, {
    String? brand,
    String? notes,
    String? photoPath,
  });
}
