import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';
import '../data/drift_repositories.dart';
import '../domain/shopping_list_repository.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final shoppingListRepositoryProvider = Provider<ShoppingListRepository>(
  (ref) => DriftShoppingListRepository(ref.watch(appDatabaseProvider)),
);

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) => DriftProductRepository(ref.watch(appDatabaseProvider)),
);

final listsProvider = StreamProvider.autoDispose<List<ShoppingList>>(
  (ref) => ref.watch(shoppingListRepositoryProvider).watchLists(),
);

final archivedListsProvider = StreamProvider.autoDispose<List<ShoppingList>>(
  (ref) => ref.watch(shoppingListRepositoryProvider).watchArchived(),
);

/// Manutenção na abertura: arquiva concluídas com mais de 24h.
final homeMaintenanceProvider = FutureProvider<void>(
  (ref) => ref.read(shoppingListRepositoryProvider).archiveOldCompleted(),
);

final listProvider =
    StreamProvider.autoDispose.family<ShoppingList?, String>(
  (ref, id) => ref.watch(shoppingListRepositoryProvider).watchList(id),
);

final listItemsProvider =
    StreamProvider.autoDispose.family<List<ItemWithProduct>, String>(
  (ref, listId) =>
      ref.watch(shoppingListRepositoryProvider).watchItems(listId),
);

final categoriesProvider = StreamProvider.autoDispose<List<Category>>(
  (ref) => ref.watch(productRepositoryProvider).watchCategories(),
);

/// Custo estimado da lista: itens marcados usam o preço real; os demais,
/// o último preço pago no histórico. Null = nenhum preço conhecido.
final estimatedTotalProvider =
    FutureProvider.autoDispose.family<double?, String>((ref, listId) async {
  final items = ref.watch(listItemsProvider(listId)).value;
  if (items == null || items.isEmpty) return null;

  final productRepo = ref.watch(productRepositoryProvider);
  var total = 0.0;
  var known = 0;
  for (final e in items) {
    final price = e.item.unitPrice ??
        await productRepo.lastPrice(e.product.id);
    if (price != null && price > 0) {
      total += e.item.quantity * price;
      known++;
    }
  }
  return known == 0 ? null : total;
});
