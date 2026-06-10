import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';

abstract interface class BudgetRepository {
  Stream<MonthlyBudget?> watchBudget(int year, int month);

  /// Gasto real do mês (compras concluídas).
  Stream<double> watchMonthlySpend(int year, int month);

  /// Gasto do mês por categoria, do maior para o menor.
  Stream<List<CategorySpend>> watchSpendByCategory(int year, int month);

  /// Evolução: total por mês dos últimos [months] meses.
  Stream<List<MonthlySpend>> watchMonthlyTotals(int months);

  /// Top produtos do mês por gasto.
  Stream<List<ProductSpend>> watchTopProducts(int year, int month);

  /// Gasto por mercado no mês.
  Stream<List<StoreSpend>> watchSpendByStore(int year, int month);

  Future<void> setLimit(int year, int month, double limit);
}
