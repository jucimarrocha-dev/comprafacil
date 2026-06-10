import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/models.dart';
import '../../shopping_list/presentation/providers.dart';
import '../data/drift_inventory_repository.dart';
import '../domain/inventory_repository.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => DriftInventoryRepository(ref.watch(appDatabaseProvider)),
);

final inventoryProvider =
    StreamProvider.autoDispose<List<InventoryWithProduct>>(
  (ref) => ref.watch(inventoryRepositoryProvider).watchInventory(),
);
