import 'package:drift/drift.dart';

import '../app_database.dart';
import '../models.dart';
import '../tables.dart';

part 'budget_dao.g.dart';

@DriftAccessor(
  tables: [MonthlyBudgets, ListItems, ShoppingLists, Products, Categories],
)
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

  /// Gasto do mês agrupado por categoria, do maior para o menor.
  Stream<List<CategorySpend>> watchSpendByCategory(int year, int month) {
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
      innerJoin(products, products.id.equalsExp(listItems.productId)),
      leftOuterJoin(categories, categories.id.equalsExp(products.categoryId)),
    ])
      ..where(
        shoppingLists.status.equalsValue(ListStatus.done) &
            shoppingLists.completedAt.isBiggerOrEqualValue(start) &
            shoppingLists.completedAt.isSmallerThanValue(end),
      );

    return query.watch().map((rows) {
      final totals = <String, ({String icon, double total})>{};
      for (final row in rows) {
        final item = row.readTable(listItems);
        final category = row.readTableOrNull(categories);
        final name = category?.name ?? 'Outros';
        final icon = category?.icon ?? '🛒';
        final previous = totals[name]?.total ?? 0;
        totals[name] = (
          icon: icon,
          total: previous + item.quantity * (item.unitPrice ?? 0),
        );
      }
      final result = [
        for (final e in totals.entries)
          CategorySpend(name: e.key, icon: e.value.icon, total: e.value.total),
      ]..sort((a, b) => b.total.compareTo(a.total));
      return result;
    });
  }
}
