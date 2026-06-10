import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../shopping_list/presentation/providers.dart';
import '../data/drift_budget_repository.dart';
import '../domain/budget_repository.dart';

final budgetRepositoryProvider = Provider<BudgetRepository>(
  (ref) => DriftBudgetRepository(ref.watch(appDatabaseProvider)),
);

/// (ano, mês) sendo visualizado na tela de orçamento.
class SelectedMonthNotifier extends Notifier<(int, int)> {
  @override
  (int, int) build() {
    final now = DateTime.now();
    return (now.year, now.month);
  }

  void previous() {
    final d = DateTime(state.$1, state.$2 - 1);
    state = (d.year, d.month);
  }

  void next() {
    final d = DateTime(state.$1, state.$2 + 1);
    state = (d.year, d.month);
  }
}

final selectedMonthProvider =
    NotifierProvider<SelectedMonthNotifier, (int, int)>(
  SelectedMonthNotifier.new,
);

final monthlyBudgetProvider = StreamProvider.autoDispose<MonthlyBudget?>(
  (ref) {
    final (year, month) = ref.watch(selectedMonthProvider);
    return ref.watch(budgetRepositoryProvider).watchBudget(year, month);
  },
);

final monthlySpendProvider = StreamProvider.autoDispose<double>(
  (ref) {
    final (year, month) = ref.watch(selectedMonthProvider);
    return ref.watch(budgetRepositoryProvider).watchMonthlySpend(year, month);
  },
);
