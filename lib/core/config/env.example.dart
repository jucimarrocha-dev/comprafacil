/// Modelo de configuração. Copie para `env.dart` (mesma pasta) e preencha
/// com os valores de Settings > API do seu projeto Supabase.
/// `env.dart` está no .gitignore — nunca versione suas chaves.
abstract final class Env {
  static const supabaseUrl = 'https://ycvrrroavefazgyuuwua.supabase.co';
  static const supabaseAnonKey =
      'sb_publishable_rfTeRc8IlInrC18zPK4x1A_ZdzL2e_5';

  /// Client ID OAuth tipo "Web" do Google Cloud Console
  /// (ver docs/GOOGLE_LOGIN.md). Vazio = botão Google oculto.
  static const googleWebClientId = '';

  /// DSN do Sentry (crash reporting) — sentry.io, plano grátis.
  /// Vazio = desativado.
  static const sentryDsn = '';
}
