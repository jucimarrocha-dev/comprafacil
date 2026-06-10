import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';

abstract interface class ReminderRepository {
  Stream<List<Reminder>> watchReminders();

  Future<void> addReminder({
    required String title,
    required DateTime firstDate,
    int? repeatDays,
  });

  Future<void> setEnabled(String id, bool enabled);

  Future<void> deleteReminder(String id);

  /// Avança lembretes recorrentes vencidos para a próxima ocorrência futura
  /// e retorna todos os lembretes atualizados.
  Future<List<Reminder>> advanceOverdueAndGetAll();

  /// Sugestões preditivas por frequência de compra.
  Future<List<PurchaseSuggestion>> purchaseSuggestions();
}
