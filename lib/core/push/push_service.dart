import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../notifications/notification_service.dart';

/// Push via servidor (FCM): chega com o app fechado, em qualquer aparelho.
/// - App fechado/segundo plano: o sistema exibe a notificação sozinho.
/// - App aberto: onMessage → exibimos via NotificationService.
class PushService {
  PushService(this._notifications);

  final NotificationService _notifications;
  bool _ready = false;

  String? lastError;

  Future<void> init() async {
    if (!Platform.isAndroid || _ready) return;
    try {
      await Firebase.initializeApp();
      await FirebaseMessaging.instance.requestPermission();

      // Mensagens recebidas com o app em primeiro plano.
      FirebaseMessaging.onMessage.listen((message) {
        final notification = message.notification;
        if (notification != null) {
          _notifications.showNow(
            message.hashCode & 0x7fffffff,
            notification.title ?? '🛒 Lista Fácil',
            notification.body ?? '',
          );
        }
      });
      _ready = true;
    } catch (e) {
      _ready = false;
      lastError = 'push init: $e';
    }
  }

  Future<String?> token() async {
    if (!_ready) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      lastError = 'token: $e';
      return null;
    }
  }

  Stream<String> get onTokenRefresh =>
      FirebaseMessaging.instance.onTokenRefresh;
}
