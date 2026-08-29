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
          appName: 'Lista Fácil',
          appUserModelId: 'com.jucimar.comprafacil',
          guid: 'd49b0314-ee7a-4626-bf79-97cdb8a991bb',
        ),
      );
      await _plugin.initialize(settings);
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      // Alarmes exatos (Android 12+) — sem isso o sistema pode atrasar
      // ou descartar lembretes agendados.
      //
      // Só pede se ainda não temos: requestExactAlarmsPermission() abre a
      // tela de Configurações do sistema, e em imagens que não têm essa
      // tela (emulador AOSP, ROMs enxutas) o plugin responde duas vezes ao
      // MethodChannel e DERRUBA o app com "Reply already submitted" — um
      // crash em Java que nenhum try/catch do Dart intercepta.
      if (android != null &&
          !(await android.canScheduleExactNotifications() ?? false)) {
        await android.requestExactAlarmsPermission();
      }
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
    final scheduledDate = tz.TZDateTime.from(when, tz.local);
    try {
      // Exato: dispara na hora certa mesmo com o aparelho em repouso.
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        _details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      // Sem permissão de alarme exato → tenta inexato (pode atrasar).
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          scheduledDate,
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e2) {
        lastError = 'schedule: $e2';
      }
    }
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  /// O sistema deixa este app notificar?
  ///
  /// Quando é `false`, TUDO falha em silêncio: o lembrete é criado, aparece
  /// na lista, e a hora passa sem nada acontecer. Vale avisar na tela.
  /// Fora do Android não há o que checar — assume permitido.
  Future<bool> areNotificationsEnabled() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      return await android.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true; // na dúvida não alarma
    }
  }

  /// Pede a permissão de notificação. Retorna se ficou permitida.
  ///
  /// Se a pessoa já negou de forma definitiva, o Android nem exibe o
  /// diálogo e isto volta `false` — aí só resta mandá-la às Configurações.
  Future<bool> requestNotificationsPermission() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      return await android.requestNotificationsPermission() ?? false;
    } catch (e) {
      lastError = 'permissão: $e';
      return false;
    }
  }

  /// Estado real das permissões/agendamentos no aparelho (diagnóstico).
  Future<Map<String, String>> diagnostics() async {
    final result = <String, String>{
      'Serviço inicializado': _ready ? 'sim' : 'NÃO',
      if (lastError != null) 'Último erro': lastError!,
    };
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        result['Permissão de notificação'] =
            (await android.areNotificationsEnabled() ?? false)
                ? 'concedida'
                : 'NEGADA';
        result['Alarme exato permitido'] =
            (await android.canScheduleExactNotifications() ?? false)
                ? 'sim'
                : 'NÃO (vai usar inexato)';
      }
      final pending = await _plugin.pendingNotificationRequests();
      result['Notificações agendadas'] = pending.length.toString();
    } catch (e) {
      result['Erro no diagnóstico'] = '$e';
    }
    return result;
  }
}
