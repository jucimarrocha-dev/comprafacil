import 'package:drift/drift.dart';

import '../app_database.dart';
import '../models.dart';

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

  /// Lista conta pro relatório se está concluída OU já foi arquivada --
  /// arquivar só tira da tela inicial (limpeza automática 24h depois de
  /// concluída, ver `archiveOldCompleted`), não desfaz a compra. Filtrar só
  /// por `done` fazia o gasto reportado cair pra zero um dia depois de toda
  /// compra -- é a mesma condição que já decide o cadeado de "somente
  /// leitura" na tela da lista.
  Expression<bool> get _isCompletedOrArchived =>
      shoppingLists.status.equalsValue(ListStatus.done) |
      shoppingLists.status.equalsValue(ListStatus.archived);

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
        _isCompletedOrArchived &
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
        _isCompletedOrArchived &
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

  /// Total gasto por mês nos últimos [months] meses (mais antigo primeiro).
  Stream<List<MonthlySpend>> watchMonthlyTotals(int months) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - (months - 1));

    final query = _doneItemsQuery()
      ..where(shoppingLists.completedAt.isBiggerOrEqualValue(start));

    return query.watch().map((rows) {
      final totals = <(int, int), double>{};
      for (final row in rows) {
        final list = row.readTable(shoppingLists);
        final item = row.readTable(listItems);
        final d = list.completedAt;
        if (d == null) continue;
        final key = (d.year, d.month);
        totals[key] =
            (totals[key] ?? 0) + item.quantity * (item.unitPrice ?? 0);
      }
      return [
        for (var i = months - 1; i >= 0; i--)
          () {
            final d = DateTime(now.year, now.month - i);
            return MonthlySpend(
              year: d.year,
              month: d.month,
              total: totals[(d.year, d.month)] ?? 0,
            );
          }(),
      ];
    });
  }

  /// Top produtos do mês por gasto.
  Stream<List<ProductSpend>> watchTopProducts(
    int year,
    int month, {
    int limit = 5,
  }) {
    final start = DateTime(year, month);
    final end = DateTime(year, month + 1);

    final query = _doneItemsQuery()
      ..where(
        shoppingLists.completedAt.isBiggerOrEqualValue(start) &
            shoppingLists.completedAt.isSmallerThanValue(end),
      );

    return query.watch().map((rows) {
      final totals = <String, double>{};
      for (final row in rows) {
        final item = row.readTable(listItems);
        final product = row.readTableOrNull(products);
        final name = product?.name ?? '?';
        totals[name] =
            (totals[name] ?? 0) + item.quantity * (item.unitPrice ?? 0);
      }
      final result = [
        for (final e in totals.entries)
          ProductSpend(name: e.key, total: e.value),
      ]..sort((a, b) => b.total.compareTo(a.total));
      return result.take(limit).toList();
    });
  }

  /// Gasto por mercado no mês.
  Stream<List<StoreSpend>> watchSpendByStore(int year, int month) {
    final start = DateTime(year, month);
    final end = DateTime(year, month + 1);

    final query = _doneItemsQuery()
      ..where(
        shoppingLists.completedAt.isBiggerOrEqualValue(start) &
            shoppingLists.completedAt.isSmallerThanValue(end),
      );

    return query.watch().map((rows) {
      final totals = <String, double>{};
      for (final row in rows) {
        final list = row.readTable(shoppingLists);
        final item = row.readTable(listItems);
        final store = list.storeName ?? 'Sem mercado';
        totals[store] =
            (totals[store] ?? 0) + item.quantity * (item.unitPrice ?? 0);
      }
      return [
        for (final e in totals.entries)
          StoreSpend(store: e.key, total: e.value),
      ]..sort((a, b) => b.total.compareTo(a.total));
    });
  }

  /// Itens comprados (com preço) de listas concluídas, com produto resolvido.
  JoinedSelectStatement<HasResultSet, dynamic> _doneItemsQuery() {
    return (select(listItems)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.isChecked.equals(true) &
                t.unitPrice.isNotNull(),
          ))
        .join([
      innerJoin(shoppingLists, shoppingLists.id.equalsExp(listItems.listId)),
      leftOuterJoin(products, products.id.equalsExp(listItems.productId)),
    ])
      ..where(_isCompletedOrArchived);
  }
}
