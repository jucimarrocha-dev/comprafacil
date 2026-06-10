import 'package:drift/drift.dart';

import '../app_database.dart';
import '../models.dart';
import '../tables.dart';

part 'reminder_dao.g.dart';

@DriftAccessor(tables: [Reminders, ListItems, ShoppingLists, Products])
class ReminderDao extends DatabaseAccessor<AppDatabase>
    with _$ReminderDaoMixin {
  ReminderDao(super.db);

  Stream<List<Reminder>> watchReminders() => (select(reminders)
        ..orderBy([(t) => OrderingTerm.asc(t.nextDate)]))
      .watch();

  Future<List<Reminder>> getAll() => select(reminders).get();

  Future<void> upsertReminder(RemindersCompanion entry) =>
      into(reminders).insertOnConflictUpdate(entry);

  Future<void> updateReminder(String id, RemindersCompanion changes) =>
      (update(reminders)..where((t) => t.id.equals(id))).write(changes);

  Future<void> deleteReminder(String id) =>
      (delete(reminders)..where((t) => t.id.equals(id))).go();

  /// Sugestões preditivas: produtos comprados 3+ vezes cuja frequência média
  /// indica que está na hora de comprar de novo.
  Future<List<PurchaseSuggestion>> purchaseSuggestions() async {
    final rows = await ((select(listItems)
              ..where((t) => t.deletedAt.isNull() & t.isChecked.equals(true)))
            .join([
      innerJoin(shoppingLists, shoppingLists.id.equalsExp(listItems.listId)),
      innerJoin(products, products.id.equalsExp(listItems.productId)),
    ])
          ..where(
            shoppingLists.status.equalsValue(ListStatus.done) &
                shoppingLists.completedAt.isNotNull(),
          ))
        .get();

    // Datas de compra (por dia) de cada produto.
    final purchases = <String, ({String name, Set<DateTime> days})>{};
    for (final row in rows) {
      final product = row.readTable(products);
      final completed = row.readTable(shoppingLists).completedAt!;
      final day = DateTime(completed.year, completed.month, completed.day);
      final entry = purchases[product.id];
      if (entry == null) {
        purchases[product.id] = (name: product.name, days: {day});
      } else {
        entry.days.add(day);
      }
    }

    final now = DateTime.now();
    final suggestions = <PurchaseSuggestion>[];
    for (final e in purchases.entries) {
      final days = e.value.days.toList()..sort();
      if (days.length < 3) continue;
      final avgDays =
          days.last.difference(days.first).inDays / (days.length - 1);
      if (avgDays < 1) continue;
      final daysSince = now.difference(days.last).inDays;
      if (daysSince >= avgDays * 0.9) {
        suggestions.add(
          PurchaseSuggestion(
            productId: e.key,
            name: e.value.name,
            avgDays: avgDays,
            daysSince: daysSince,
          ),
        );
      }
    }
    suggestions.sort(
      (a, b) =>
          (b.daysSince / b.avgDays).compareTo(a.daysSince / a.avgDays),
    );
    return suggestions;
  }
}
