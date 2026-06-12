import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/providers.dart';
import '../../features/family/presentation/providers.dart';
import '../../features/reminders/presentation/providers.dart';
import 'push_service.dart';

final pushServiceProvider = Provider<PushService>(
  (ref) => PushService(ref.watch(notificationServiceProvider)),
);

/// Registra o token FCM do aparelho no Supabase (tabela device_tokens).
/// Roda quando há login + família; re-registra se o token mudar.
final pushRegistrarProvider = FutureProvider<void>((ref) async {
  if (!Platform.isAndroid) return;
  final session = ref.watch(sessionProvider);
  final family = ref.watch(familyProvider).value;
  if (session == null || family == null) return;

  final push = ref.watch(pushServiceProvider);
  await push.init();

  Future<void> register(String token) async {
    try {
      await ref.read(supabaseClientProvider).from('device_tokens').upsert({
        'token': token,
        'user_id': session.user.id,
        'family_id': family.id,
        'platform': 'android',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {
      // Tabela ainda não criada / offline — tenta no próximo app start.
    }
  }

  final token = await push.token();
  if (token != null) await register(token);

  final sub = push.onTokenRefresh.listen(register);
  ref.onDispose(sub.cancel);
});
