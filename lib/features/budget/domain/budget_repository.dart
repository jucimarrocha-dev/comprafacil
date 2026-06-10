import '../../../core/database/app_database.dart';

abstract interface class BudgetRepository {
  Stream<MonthlyBudget?> watchBudget(int year, int month);

  /// Gasto real do mês (compras concluídas).
  Stream<double> watchMonthlySpend(int year, int month);

  Future<void> setLimit(int year, int month, double limit);
}
