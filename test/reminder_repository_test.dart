import 'package:comprafacil/core/database/app_database.dart';
import 'package:comprafacil/features/reminders/data/drift_reminder_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late DriftReminderRepository repo;

  setUp(() {
    db = createTestDb();
    repo = DriftReminderRepository(db);
  });

  tearDown(() => db.close());

  test('cria, desativa e exclui lembrete', () async {
    await repo.addReminder(
      title: 'Ração',
      firstDate: DateTime.now().add(const Duration(days: 1)),
      repeatDays: 7,
    );
    var all = await repo.watchReminders().first;
    expect(all.single.enabled, isTrue);

    await repo.setEnabled(all.single.id, false);
    all = await repo.watchReminders().first;
    expect(all.single.enabled, isFalse);

    await repo.deleteReminder(all.single.id);
    expect(await repo.watchReminders().first, isEmpty);
  });

  test('excluir lembrete é soft delete e vira tombstone para o sync',
      () async {
    await repo.addReminder(
      title: 'Filtro de água',
      firstDate: DateTime.now().add(const Duration(days: 3)),
    );
    final created = (await repo.watchReminders().first).single;

    await repo.deleteReminder(created.id);

    // Some da UI...
    expect(await repo.watchReminders().first, isEmpty);
    // ...e do agendamento de notificação.
    expect(await db.reminderDao.getAll(), isEmpty);

    // Mas continua no banco como tombstone, senão a exclusão não sobe e
    // o lembrete volta no próximo pull.
    final withDeleted = await db.reminderDao.getAllIncludingDeleted();
    expect(withDeleted.single.id, created.id);
    expect(withDeleted.single.deletedAt, isNotNull);
    expect(withDeleted.single.updatedAt, isNotNull);
  });

  test('lembrete excluído não é reagendado pelo advanceOverdue', () async {
    await repo.addReminder(
      title: 'Vencido',
      firstDate: DateTime.now().subtract(const Duration(days: 5)),
      repeatDays: 7,
    );
    final created = (await repo.watchReminders().first).single;
    await repo.deleteReminder(created.id);

    expect(await repo.advanceOverdueAndGetAll(), isEmpty);
  });

  test('advanceOverdue avança recorrentes vencidos para o futuro', () async {
    final now = DateTime.now();
    await repo.addReminder(
      title: 'Café',
      firstDate: now.subtract(const Duration(days: 10)),
      repeatDays: 7,
    );
    final all = await repo.advanceOverdueAndGetAll();
    final next = all.single.nextDate;
    expect(next.isAfter(now), isTrue);
    expect(next.difference(now).inDays, lessThanOrEqualTo(7));
  });

  test('lembrete único vencido não é avançado', () async {
    final past = DateTime.now().subtract(const Duration(days: 2));
    await repo.addReminder(title: 'Uma vez', firstDate: past);
    final all = await repo.advanceOverdueAndGetAll();
    // O banco persiste datas com precisão de segundos.
    expect(
      all.single.nextDate.difference(past).inSeconds.abs(),
      lessThanOrEqualTo(1),
    );
  });

  test('sugestão preditiva após 3 compras com intervalo regular', () async {
    const uuid = Uuid();
    final now = DateTime.now();
    final product = await db.productDao.getOrCreate(name: 'Leite');

    // Compras concluídas há 21, 14 e 7 dias → média 7; última há 7 dias.
    for (final daysAgo in const [21, 14, 7]) {
      final when = now.subtract(Duration(days: daysAgo));
      final listId = uuid.v4();
      await db.shoppingListDao.insertList(
        ShoppingListsCompanion.insert(
          id: listId,
          name: 'Compra',
          status: const Value(ListStatus.done),
          completedAt: Value(when),
          createdAt: when,
          updatedAt: when,
        ),
      );
      await db.shoppingListDao.insertItem(
        ListItemsCompanion.insert(
          id: uuid.v4(),
          listId: listId,
          productId: product.id,
          isChecked: const Value(true),
          createdAt: when,
          updatedAt: when,
        ),
      );
    }

    final suggestions = await repo.purchaseSuggestions();
    expect(suggestions.any((s) => s.name == 'Leite'), isTrue);
    final leite = suggestions.firstWhere((s) => s.name == 'Leite');
    expect(leite.avgDays, closeTo(7, 0.5));
  });
}
