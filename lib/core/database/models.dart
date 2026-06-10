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
