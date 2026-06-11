import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/prefs.dart';

final supabaseClientProvider =
    Provider<SupabaseClient>((_) => Supabase.instance.client);

final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(supabaseClientProvider).auth.onAuthStateChange,
);

/// Sessão atual (null = não logado). Rebuilda a cada mudança de auth.
final sessionProvider = Provider<Session?>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(supabaseClientProvider).auth.currentSession;
});

/// "Usar sem conta": app 100% local, sync desativado.
class OfflineModeNotifier extends Notifier<bool> {
  static const _key = 'offlineMode';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  void set(bool value) {
    state = value;
    ref.read(sharedPreferencesProvider).setBool(_key, value);
  }
}

final offlineModeProvider =
    NotifierProvider<OfflineModeNotifier, bool>(OfflineModeNotifier.new);

/// Login Google nativo (Android): seletor de contas → idToken → Supabase.
/// Retorna false se o usuário cancelou.
Future<bool> signInWithGoogle(SupabaseClient client) async {
  if (Env.googleWebClientId.isEmpty) {
    throw StateError(
      'Google não configurado — ver docs/GOOGLE_LOGIN.md',
    );
  }
  final googleSignIn = GoogleSignIn(serverClientId: Env.googleWebClientId);
  final account = await googleSignIn.signIn();
  if (account == null) return false; // cancelado pelo usuário

  final auth = await account.authentication;
  final idToken = auth.idToken;
  if (idToken == null) {
    throw StateError('Google não retornou o idToken.');
  }
  await client.auth.signInWithIdToken(
    provider: OAuthProvider.google,
    idToken: idToken,
    accessToken: auth.accessToken,
  );
  return true;
}
