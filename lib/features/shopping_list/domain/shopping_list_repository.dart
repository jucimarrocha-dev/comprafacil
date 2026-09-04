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

  /// Listas arquivadas (histórico).
  Stream<List<ShoppingList>> watchArchived();

  /// Arquiva automaticamente as concluídas há mais de [age].
  Future<void> archiveOldCompleted({Duration age});
  Future<String> duplicateList(String id);

  /// Conclui a compra: marca como done, grava o histórico de preços
  /// (PriceRecord, com o mercado) e atualiza o estoque. [lat]/[lng] só
  /// entram se a localização estava disponível — usados pra completar a
  /// coordenada de um mercado que ainda não tinha uma.
  Future<void> completeList(
    String id, {
    String? storeName,
    double? lat,
    double? lng,
  });

  /// Mercados usados recentemente (sugestões ao concluir).
  Future<List<String>> recentStores();

  /// Todos os mercados conhecidos, com coordenada ou não — usado pra achar
  /// o mais próximo da posição atual ao concluir uma compra.
  Future<List<Store>> allStores();

  Future<void> addItem({
    required String listId,
    required String productName,
    String? productId,
    String? categoryId,
    double quantity,
    String? note,
    String? barcode,
    String? brand,
    double? packageQuantity,
    String? packageUnit,
    // Usados pela importação de cupom fiscal: o item já foi comprado (é um
    // registro retroativo), então entra direto marcado e com o preço pago
    // em vez do fluxo normal (criar → marcar → informar preço em 2 passos).
    double? unitPrice,
    bool checked,
  });
  Future<void> toggleItem(
    String itemId, {
    required bool checked,
    double? unitPrice,
    double? quantity,
  });
  Future<void> removeItem(String itemId);

  /// Desfaz um removeItem (limpa o soft delete).
  Future<void> restoreItem(String itemId);
}

abstract interface class ProductRepository {
  Stream<List<Category>> watchCategories();
  Future<List<Product>> search(String query);
  Future<double?> lastPrice(String productId);

  /// Histórico de preços (mais recentes primeiro).
  Future<List<PriceRecord>> priceHistory(String productId);

  /// Comparador: preços por mercado (mais barato primeiro).
  Future<List<StorePriceStats>> storePriceStats(String productId);

  /// Produto já conhecido pelo código de barras (null se nunca comprado).
  Future<Product?> byBarcode(String barcode);

  /// Reusa ou cria um produto pelo nome (para estoque manual etc.).
  Future<Product> getOrCreateProduct({
    required String name,
    String? categoryId,
  });

  /// Cria uma categoria personalizada.
  Future<Category> createCategory({required String name, String icon});

  /// Categoria pelo nome (case-insensitive) -- reaproveita se já existir,
  /// cria se não. Usado pro cadastro automático de categoria (scanner de
  /// código de barras e, futuramente, importação de nota fiscal) em vez de
  /// jogar tudo em "Outros" quando a categoria sugerida não existe ainda.
  Future<Category> findOrCreateCategoryByName({
    required String name,
    String icon,
  });

  /// Atualiza a ficha do produto. [photoPath] só é gravado se não for null.
  Future<void> updateProduct(
    String id, {
    String? brand,
    String? notes,
    String? photoPath,
  });
}
