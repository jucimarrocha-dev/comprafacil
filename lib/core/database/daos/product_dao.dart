import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';
import '../models.dart';

part 'product_dao.g.dart';

@DriftAccessor(tables: [Products, Categories, PriceRecords])
class ProductDao extends DatabaseAccessor<AppDatabase> with _$ProductDaoMixin {
  ProductDao(super.db);

  static const _uuid = Uuid();

  Stream<List<Category>> watchCategories() => (select(categories)
        ..orderBy([(t) => OrderingTerm.asc(t.aisleOrder)]))
      .watch();

  /// Cria categoria personalizada, posicionada antes de "Outros".
  Future<Category> createCategory({
    required String name,
    String icon = '🏷️',
  }) async {
    final all = await (select(categories)
          ..where((t) => t.aisleOrder.isSmallerThanValue(99)))
        .get();
    final maxOrder = all.isEmpty
        ? 0
        : all.map((c) => c.aisleOrder).reduce((a, b) => a > b ? a : b);
    final category = Category(
      id: _uuid.v4(),
      name: name,
      icon: icon,
      aisleOrder: maxOrder + 1,
    );
    await into(categories).insert(category);
    return category;
  }

  /// Reaproveita a categoria pelo nome (case-insensitive) em vez de criar
  /// uma nova a cada scan/importação parecida -- mesmo padrão do
  /// `StoreDao.findOrCreateByName` pra mercado.
  Future<Category> findOrCreateCategoryByName(
    String name, {
    String icon = '🏷️',
  }) async {
    final existing = await (select(categories)
          ..where((t) => t.name.lower().equals(name.toLowerCase()))
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) return existing;
    return createCategory(name: name, icon: icon);
  }

  Future<Category> getFallbackCategory() async {
    final all = await (select(categories)
          ..orderBy([(t) => OrderingTerm.desc(t.aisleOrder)])
          ..limit(1))
        .get();
    return all.first; // 'Outros' (aisleOrder 99), semeada no onCreate
  }

  /// Autocomplete por histórico.
  Future<List<Product>> search(String query) {
    final q = '%${query.toLowerCase()}%';
    return (select(products)
          ..where((t) => t.deletedAt.isNull() & t.name.lower().like(q))
          ..orderBy([(t) => OrderingTerm.asc(t.name)])
          ..limit(8))
        .get();
  }

  /// Produto pelo código de barras (se já comprado antes).
  Future<Product?> byBarcode(String barcode) => (select(products)
        ..where((t) => t.deletedAt.isNull() & t.barcode.equals(barcode))
        ..limit(1))
      .getSingleOrNull();

  /// Reusa produto existente (por código de barras ou nome) ou cria um novo.
  Future<Product> getOrCreate({
    required String name,
    String? categoryId,
    String? barcode,
    String? brand,
    double? packageQuantity,
    String? packageUnit,
  }) async {
    if (barcode != null) {
      final byCode = await byBarcode(barcode);
      if (byCode != null) return byCode;
    }

    final existing = await (select(products)
          ..where(
            (t) =>
                t.deletedAt.isNull() & t.name.lower().equals(name.toLowerCase()),
          )
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) {
      // Enriquece com o barcode/marca/embalagem recém-descobertos.
      if ((barcode != null && existing.barcode == null) ||
          (brand != null && existing.brand == null) ||
          (packageQuantity != null && existing.packageQuantity == null)) {
        await updateProduct(
          existing.id,
          ProductsCompanion(
            barcode: barcode != null && existing.barcode == null
                ? Value(barcode)
                : const Value.absent(),
            brand: brand != null && existing.brand == null
                ? Value(brand)
                : const Value.absent(),
            packageQuantity:
                packageQuantity != null && existing.packageQuantity == null
                    ? Value(packageQuantity)
                    : const Value.absent(),
            packageUnit:
                packageQuantity != null && existing.packageQuantity == null
                    ? Value(packageUnit)
                    : const Value.absent(),
            updatedAt: Value(DateTime.now()),
            isDirty: const Value(true),
          ),
        );
      }
      return existing;
    }

    final now = DateTime.now();
    final resolvedCategoryId =
        categoryId ?? (await getFallbackCategory()).id;
    final product = Product(
      id: _uuid.v4(),
      name: name,
      brand: brand,
      categoryId: resolvedCategoryId,
      photoPath: null,
      barcode: barcode,
      notes: null,
      defaultUnit: 'un',
      packageQuantity: packageQuantity,
      packageUnit: packageUnit,
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
      isDirty: true,
    );
    await into(products).insert(product);
    return product;
  }

  Future<void> updateProduct(String id, ProductsCompanion changes) =>
      (update(products)..where((t) => t.id.equals(id))).write(changes);

  /// Histórico de preços do produto (mais recentes primeiro).
  Future<List<PriceRecord>> priceHistory(String productId, {int limit = 12}) =>
      (select(priceRecords)
            ..where((t) => t.productId.equals(productId))
            ..orderBy([(t) => OrderingTerm.desc(t.date)])
            ..limit(limit))
          .get();

  /// Comparador: estatísticas de preço por mercado, da mais barata
  /// para a mais cara.
  Future<List<StorePriceStats>> storePriceStats(String productId) async {
    final records = await (select(priceRecords)
          ..where((t) => t.productId.equals(productId))
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .get();

    final byStore = <String, List<PriceRecord>>{};
    for (final r in records) {
      final store = (r.storeName?.isNotEmpty ?? false)
          ? r.storeName!
          : 'Sem mercado';
      byStore.putIfAbsent(store, () => []).add(r);
    }

    final stats = [
      for (final e in byStore.entries)
        StorePriceStats(
          store: e.key,
          lowestPrice:
              e.value.map((r) => r.price).reduce((a, b) => a < b ? a : b),
          latestPrice: e.value.first.price, // já ordenado por data desc
          latestDate: e.value.first.date,
          samples: e.value.length,
        ),
    ]..sort((a, b) => a.lowestPrice.compareTo(b.lowestPrice));
    return stats;
  }

  /// Último preço pago — usado para pré-preencher e estimar totais.
  Future<double?> lastPrice(String productId) async {
    final record = await (select(priceRecords)
          ..where((t) => t.productId.equals(productId))
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .getSingleOrNull();
    return record?.price;
  }
}
