import 'app_database.dart';

/// Item da lista com o produto e a categoria resolvidos (join).
class ItemWithProduct {
  const ItemWithProduct({
    required this.item,
    required this.product,
    this.category,
  });

  final ListItem item;
  final Product product;
  final Category? category;

  double get lineTotal => item.quantity * (item.unitPrice ?? 0);
}

/// Item de estoque com o produto e a categoria resolvidos (join).
class InventoryWithProduct {
  const InventoryWithProduct({
    required this.item,
    required this.product,
    this.category,
  });

  final InventoryItem item;
  final Product product;
  final Category? category;

  /// Estoque baixo: atingiu o mínimo configurado.
  bool get isLow => item.quantity <= item.minQuantity;
}

/// Gasto agregado por categoria (relatórios).
class CategorySpend {
  const CategorySpend({
    required this.name,
    required this.icon,
    required this.total,
  });

  final String name;
  final String icon;
  final double total;
}
