import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/models.dart';
import '../../budget/presentation/providers.dart';

final spendByCategoryProvider =
    StreamProvider.autoDispose<List<CategorySpend>>(
  (ref) {
    final (year, month) = ref.watch(selectedMonthProvider);
    return ref
        .watch(budgetRepositoryProvider)
        .watchSpendByCategory(year, month);
  },
);

final monthlyTotalsProvider = StreamProvider.autoDispose<List<MonthlySpend>>(
  (ref) => ref.watch(budgetRepositoryProvider).watchMonthlyTotals(6),
);

final topProductsProvider = StreamProvider.autoDispose<List<ProductSpend>>(
  (ref) {
    final (year, month) = ref.watch(selectedMonthProvider);
    return ref.watch(budgetRepositoryProvider).watchTopProducts(year, month);
  },
);

final spendByStoreProvider = StreamProvider.autoDispose<List<StoreSpend>>(
  (ref) {
    final (year, month) = ref.watch(selectedMonthProvider);
    return ref.watch(budgetRepositoryProvider).watchSpendByStore(year, month);
  },
);
