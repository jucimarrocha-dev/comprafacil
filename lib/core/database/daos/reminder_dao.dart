import 'package:drift/drift.dart';

import '../app_database.dart';
import '../models.dart';

part 'reminder_dao.g.dart';

@DriftAccessor(tables: [Reminders, ListItems, ShoppingLists, Products])
class ReminderDao extends DatabaseAccessor<AppDatabase>
    with _$ReminderDaoMixin {
  ReminderDao(super.db);

  Stream<List<Reminder>> watchReminders() => (select(reminders)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.nextDate)]))
      .watch();

  /// Lembretes vivos — é o que a UI mostra e o que agenda notificação.
  Future<List<Reminder>> getAll() =>
      (select(reminders)..where((t) => t.deletedAt.isNull())).get();

  /// Inclui os excluídos (tombstones). Só o sync usa: a exclusão precisa
  /// subir para o servidor, senão volta no próximo pull.
  Future<List<Reminder>> getAllIncludingDeleted() => select(reminders).get();

  Future<void> upsertReminder(RemindersCompanion entry) =>
      into(reminders).insertOnConflictUpdate(entry);

  Future<void> updateReminder(String id, RemindersCompanion changes) =>
      (update(reminders)..where((t) => t.id.equals(id))).write(changes);

  /// Soft delete: marca o tombstone para a exclusão propagar pelo sync.
  Future<void> deleteReminder(String id) {
    final now = DateTime.now();
    return (update(reminders)..where((t) => t.id.equals(id))).write(
      RemindersCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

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
            // Arquivada não é "não comprada" -- só saiu da tela inicial
            // (limpeza automática 24h depois de concluída). Ignorar aqui
            // esvaziava o histórico de compra de quase tudo depois de um dia.
            (shoppingLists.status.equalsValue(ListStatus.done) |
                    shoppingLists.status.equalsValue(ListStatus.archived)) &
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
