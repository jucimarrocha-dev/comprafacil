import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Notificações locais (lembretes de compra, alertas de orçamento).
/// Android: completo. Windows: aparece na central de notificações.
/// Falhas são silenciosas — notificação nunca derruba o app.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Último erro registrado (diagnóstico).
  String? lastError;

  bool get isReady => _ready;

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      // TODO: detectar timezone do aparelho (flutter_timezone) na fase Android.
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));

      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        windows: WindowsInitializationSettings(
          appName: 'CompraFacil',
          appUserModelId: 'com.jucimar.comprafacil',
          guid: 'd49b0314-ee7a-4626-bf79-97cdb8a991bb',
        ),
      );
      await _plugin.initialize(settings);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ready = true;
      lastError = null;
    } catch (e) {
      _ready = false;
      lastError = 'init: $e';
    }
  }

  NotificationDetails get _details => const NotificationDetails(
        android: AndroidNotificationDetails(
          'reminders',
          'Lembretes de compra',
          channelDescription: 'Lembretes e alertas do CompraFacil',
          importance: Importance.high,
          priority: Priority.high,
        ),
        windows: WindowsNotificationDetails(),
      );

  /// Mostra imediatamente. Retorna null se ok, ou a mensagem de erro.
  Future<String?> showNow(int id, String title, String body) async {
    if (!_ready) return lastError ?? 'Serviço não inicializado';
    try {
      await _plugin.show(id, title, body, _details);
      return null;
    } catch (e) {
      lastError = 'show: $e';
      return lastError;
    }
  }

  /// Agenda para uma data futura.
  Future<void> schedule(
    int id,
    String title,
    String body,
    DateTime when,
  ) async {
    if (!_ready || !when.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(when, tz.local),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      lastError = 'schedule: $e';
    }
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}
