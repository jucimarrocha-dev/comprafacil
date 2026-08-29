import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/prefs.dart';
import '../../auth/presentation/providers.dart';
import '../../shopping_list/presentation/providers.dart';
import '../data/drift_reminder_repository.dart';
import '../domain/reminder_repository.dart';

final notificationServiceProvider =
    Provider<NotificationService>((_) => NotificationService());

final reminderRepositoryProvider = Provider<ReminderRepository>(
  (ref) => DriftReminderRepository(ref.watch(appDatabaseProvider)),
);

/// O sistema permite notificar? Se não, os lembretes não tocam e a tela
/// precisa dizer isso — antes o app falhava em silêncio.
final notificationsAllowedProvider = FutureProvider<bool>((ref) async {
  // Depende do scheduler para ser reavaliado depois que o init pede a
  // permissão, e de novo sempre que os lembretes mudam.
  await ref.watch(reminderSchedulerProvider.future);
  return ref.watch(notificationServiceProvider).areNotificationsEnabled();
});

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

  // Com login no Android, o SERVIDOR é o dono dos lembretes: dispara o
  // push (mesmo com app fechado), avança recorrentes e desativa os únicos.
  // O app NÃO mexe no estado de disparo (evita corrida com o cron) e
  // não agenda local (evita duplicata) — só recebe o estado via sync.
  final serverHandles =
      Platform.isAndroid && ref.watch(sessionProvider) != null;

  final now = DateTime.now();
  final timers = <Timer>[];
  ref.onDispose(() {
    for (final t in timers) {
      t.cancel();
    }
  });

  if (!serverHandles) {
    // Modo local (offline ou Windows):
    // 1. Timer interno — hora exata com o app aberto.
    // 2. Alarme do sistema — app fechado no Android (sujeito à MIUI).
    final reminders = await repo.advanceOverdueAndGetAll();
    await notifications.cancelAll();
    for (final r in reminders) {
      if (!r.enabled || !r.nextDate.isAfter(now)) continue;
      final id = r.id.hashCode & 0x7fffffff;
      timers.add(
        Timer(r.nextDate.difference(now), () async {
          await notifications.showNow(
            id,
            '🛒 Lembrete de compra',
            r.title,
          );
          // Único: já cumpriu o papel. Recorrente: reagenda no rebuild.
          if (r.repeatDays == null) {
            await repo.setEnabled(r.id, false);
          }
          ref.invalidateSelf();
        }),
      );
      if (!Platform.isWindows) {
        await notifications.schedule(
          id,
          '🛒 Lembrete de compra',
          r.title,
          r.nextDate,
        );
      }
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
