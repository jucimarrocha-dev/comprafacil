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
