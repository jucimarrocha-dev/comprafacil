import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';
import '../domain/budget_repository.dart';

const _uuid = Uuid();

class DriftBudgetRepository implements BudgetRepository {
  DriftBudgetRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<MonthlyBudget?> watchBudget(int year, int month) =>
      _db.budgetDao.watchBudget(year, month);

  @override
  Stream<double> watchMonthlySpend(int year, int month) =>
      _db.budgetDao.watchMonthlySpend(year, month);

  @override
  Stream<List<CategorySpend>> watchSpendByCategory(int year, int month) =>
      _db.budgetDao.watchSpendByCategory(year, month);

  @override
  Future<void> setLimit(int year, int month, double limit) async {
    final existing = await _db.budgetDao.getBudget(year, month);
    if (existing != null) {
      await _db.budgetDao.updateBudget(
        existing.id,
        MonthlyBudgetsCompanion(
          limitValue: Value(limit),
          isDirty: const Value(true),
        ),
      );
    } else {
      await _db.budgetDao.insertBudget(
        MonthlyBudgetsCompanion.insert(
          id: _uuid.v4(),
          year: year,
          month: month,
          limitValue: limit,
        ),
      );
    }
  }
}
