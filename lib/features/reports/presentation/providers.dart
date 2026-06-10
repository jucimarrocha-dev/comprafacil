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
