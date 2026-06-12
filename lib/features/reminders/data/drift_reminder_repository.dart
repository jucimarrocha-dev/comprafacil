import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';
import '../domain/reminder_repository.dart';

const _uuid = Uuid();

class DriftReminderRepository implements ReminderRepository {
  DriftReminderRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Reminder>> watchReminders() => _db.reminderDao.watchReminders();

  @override
  Future<void> addReminder({
    required String title,
    required DateTime firstDate,
    int? repeatDays,
  }) =>
      _db.reminderDao.upsertReminder(
        RemindersCompanion.insert(
          id: _uuid.v4(),
          title: title,
          nextDate: firstDate,
          repeatDays: Value(repeatDays),
          createdAt: DateTime.now(),
          updatedAt: Value(DateTime.now()),
        ),
      );

  @override
  Future<void> setEnabled(String id, bool enabled) =>
      _db.reminderDao.updateReminder(
        id,
        RemindersCompanion(
          enabled: Value(enabled),
          updatedAt: Value(DateTime.now()),
        ),
      );

  @override
  Future<void> deleteReminder(String id) =>
      _db.reminderDao.deleteReminder(id);

  @override
  Future<List<Reminder>> advanceOverdueAndGetAll() async {
    final now = DateTime.now();
    final all = await _db.reminderDao.getAll();
    for (final r in all) {
      if (!r.nextDate.isBefore(now)) continue;
      final repeat = r.repeatDays;
      if (repeat == null || repeat <= 0) {
        // Único já disparado → desativa (o switch mostra que já passou).
        if (r.enabled) {
          await _db.reminderDao.updateReminder(
            r.id,
            RemindersCompanion(
              enabled: const Value(false),
              updatedAt: Value(now),
            ),
          );
        }
        continue;
      }
      var next = r.nextDate;
      while (next.isBefore(now)) {
        next = next.add(Duration(days: repeat));
      }
      await _db.reminderDao.updateReminder(
        r.id,
        RemindersCompanion(nextDate: Value(next), updatedAt: Value(now)),
      );
    }
    return _db.reminderDao.getAll();
  }

  @override
  Future<List<PurchaseSuggestion>> purchaseSuggestions() =>
      _db.reminderDao.purchaseSuggestions();
}
