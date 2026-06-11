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

/// Total gasto num mês (evolução mensal).
class MonthlySpend {
  const MonthlySpend({
    required this.year,
    required this.month,
    required this.total,
  });

  final int year;
  final int month;
  final double total;
}

/// Gasto agregado por produto (top produtos do mês).
class ProductSpend {
  const ProductSpend({required this.name, required this.total});

  final String name;
  final double total;
}

/// Gasto agregado por mercado.
class StoreSpend {
  const StoreSpend({required this.store, required this.total});

  final String store;
  final double total;
}

/// Estatística de preços de um produto num mercado (comparador).
class StorePriceStats {
  const StorePriceStats({
    required this.store,
    required this.lowestPrice,
    required this.latestPrice,
    required this.latestDate,
    required this.samples,
  });

  final String store;
  final double lowestPrice;
  final double latestPrice;
  final DateTime latestDate;

  /// Quantidade de registros de preço.
  final int samples;
}

/// Sugestão preditiva: "você compra X a cada N dias".
class PurchaseSuggestion {
  const PurchaseSuggestion({
    required this.productId,
    required this.name,
    required this.avgDays,
    required this.daysSince,
  });

  final String productId;
  final String name;

  /// Intervalo médio entre compras (dias).
  final double avgDays;

  /// Dias desde a última compra.
  final int daysSince;
}
