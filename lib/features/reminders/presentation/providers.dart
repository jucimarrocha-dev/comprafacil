import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/prefs.dart';
import '../../shopping_list/presentation/providers.dart';
import '../data/drift_reminder_repository.dart';
import '../domain/reminder_repository.dart';

final notificationServiceProvider =
    Provider<NotificationService>((_) => NotificationService());

final reminderRepositoryProvider = Provider<ReminderRepository>(
  (ref) => DriftReminderRepository(ref.watch(appDatabaseProvider)),
);

final remindersProvider = StreamProvider.autoDispose<List<Reminder>>(
  (ref) => ref.watch(reminderRepositoryProvider).watchReminders(),
);

/// Toggle dos lembretes preditivos (sugestões por frequência de compra).
class SmartRemindersNotifier extends Notifier<bool> {
  static const _key = 'smartReminders';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  void set(bool value) {
    state = value;
    ref.read(sharedPreferencesProvider).setBool(_key, value);
    ref.invalidate(reminderSchedulerProvider);
  }
}

final smartRemindersProvider =
    NotifierProvider<SmartRemindersNotifier, bool>(SmartRemindersNotifier.new);

/// Sugestões preditivas (vazio se o toggle estiver desligado).
final suggestionsProvider =
    FutureProvider.autoDispose<List<PurchaseSuggestion>>((ref) async {
  if (!ref.watch(smartRemindersProvider)) return const [];
  return ref.watch(reminderRepositoryProvider).purchaseSuggestions();
});

/// Agenda as notificações. Roda no início da sessão e a cada mudança
/// nos lembretes (via invalidate).
final reminderSchedulerProvider = FutureProvider<void>((ref) async {
  final notifications = ref.watch(notificationServiceProvider);
  await notifications.init();

  final repo = ref.read(reminderRepositoryProvider);
  final reminders = await repo.advanceOverdueAndGetAll();
  final now = DateTime.now();

  // Fallback Windows: o agendamento nativo (zonedSchedule) não dispara de
  // forma confiável no desktop; timers internos cobrem enquanto o app
  // estiver aberto. No Android o agendamento do sistema funciona sozinho.
  final timers = <Timer>[];
  ref.onDispose(() {
    for (final t in timers) {
      t.cancel();
    }
  });

  await notifications.cancelAll();
  for (final r in reminders) {
    if (!r.enabled || !r.nextDate.isAfter(now)) continue;
    final id = r.id.hashCode & 0x7fffffff;
    if (Platform.isWindows) {
      timers.add(
        Timer(r.nextDate.difference(now), () {
          notifications.showNow(id, '🛒 Lembrete de compra', r.title);
          // Reagenda recorrentes / atualiza a lista.
          ref.invalidateSelf();
        }),
      );
    } else {
      await notifications.schedule(
        id,
        '🛒 Lembrete de compra',
        r.title,
        r.nextDate,
      );
    }
  }

  // Preditivo: no máximo 1 notificação por dia.
  if (ref.read(smartRemindersProvider)) {
    final prefs = ref.read(sharedPreferencesProvider);
    final today = DateTime(now.year, now.month, now.day).toIso8601String();
    if (prefs.getString('lastSmartNotification') != today) {
      final suggestions = await repo.purchaseSuggestions();
      if (suggestions.isNotEmpty) {
        final names = suggestions.take(3).map((s) => s.name).join(', ');
        await notifications.showNow(
          1,
          '🛒 Está na hora de comprar',
          names,
        );
        await prefs.setString('lastSmartNotification', today);
      }
    }
  }
});
