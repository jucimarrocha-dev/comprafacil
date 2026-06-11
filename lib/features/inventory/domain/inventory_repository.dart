import '../../../core/database/models.dart';

abstract interface class InventoryRepository {
  Stream<List<InventoryWithProduct>> watchInventory();

  /// Ajusta a quantidade em [delta] (+1 / -1). Não permite negativo.
  Future<void> adjustQuantity(String inventoryItemId, double delta);

  Future<void> setMinQuantity(String inventoryItemId, double minQuantity);

  Future<void> removeFromInventory(String inventoryItemId);

  /// Cria (ou soma a) a entrada de estoque de um produto.
  /// [minQuantity] define o alerta de "acabando" (só na criação/se informado).
  Future<void> addStock(
    String productId,
    double quantity, {
    double? minQuantity,
  });
}
