import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';
import '../tables.dart';

part 'product_dao.g.dart';

@DriftAccessor(tables: [Products, Categories, PriceRecords])
class ProductDao extends DatabaseAccessor<AppDatabase> with _$ProductDaoMixin {
  ProductDao(super.db);

  static const _uuid = Uuid();

  Stream<List<Category>> watchCategories() => (select(categories)
        ..orderBy([(t) => OrderingTerm.asc(t.aisleOrder)]))
      .watch();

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

  /// Reusa produto existente (mesmo nome, case-insensitive) ou cria um novo.
  Future<Product> getOrCreate({
    required String name,
    String? categoryId,
  }) async {
    final existing = await (select(products)
          ..where(
            (t) =>
                t.deletedAt.isNull() & t.name.lower().equals(name.toLowerCase()),
          )
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) return existing;

    final now = DateTime.now();
    final resolvedCategoryId =
        categoryId ?? (await getFallbackCategory()).id;
    final product = Product(
      id: _uuid.v4(),
      name: name,
      brand: null,
      categoryId: resolvedCategoryId,
      photoPath: null,
      barcode: null,
      notes: null,
      defaultUnit: 'un',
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
