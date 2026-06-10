import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'budget_dao.g.dart';

@DriftAccessor(tables: [MonthlyBudgets, ListItems, ShoppingLists])
class BudgetDao extends DatabaseAccessor<AppDatabase> with _$BudgetDaoMixin {
  BudgetDao(super.db);

  Stream<MonthlyBudget?> watchBudget(int year, int month) =>
      (select(monthlyBudgets)
            ..where((t) => t.year.equals(year) & t.month.equals(month))
            ..limit(1))
          .watchSingleOrNull();

  Future<MonthlyBudget?> getBudget(int year, int month) =>
      (select(monthlyBudgets)
            ..where((t) => t.year.equals(year) & t.month.equals(month))
            ..limit(1))
          .getSingleOrNull();

  Future<void> insertBudget(MonthlyBudgetsCompanion entry) =>
      into(monthlyBudgets).insert(entry);

  Future<void> updateBudget(String id, MonthlyBudgetsCompanion changes) =>
      (update(monthlyBudgets)..where((t) => t.id.equals(id))).write(changes);

  /// Gasto real do mês: soma (qtd × preço) dos itens comprados em listas
  /// concluídas dentro do mês.
  Stream<double> watchMonthlySpend(int year, int month) {
    final start = DateTime(year, month);
    final end = DateTime(year, month + 1);

    final query = (select(listItems)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.isChecked.equals(true) &
                t.unitPrice.isNotNull(),
          ))
        .join([
      innerJoin(shoppingLists, shoppingLists.id.equalsExp(listItems.listId)),
    ])
      ..where(
        shoppingLists.status.equalsValue(ListStatus.done) &
            shoppingLists.completedAt.isBiggerOrEqualValue(start) &
            shoppingLists.completedAt.isSmallerThanValue(end),
      );

    return query.watch().map(
          (rows) => rows.fold<double>(0, (sum, row) {
            final item = row.readTable(listItems);
            return sum + item.quantity * (item.unitPrice ?? 0);
          }),
        );
  }
}
