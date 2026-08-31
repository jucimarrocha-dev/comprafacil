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
  /// Vazio = desativado. DSN é feito pra ser público (mesma lógica da
  /// chave anônima do Supabase acima): protege por regra do servidor,
  /// não por segredo.
  static const sentryDsn =
      'https://71a0394fdb4f511ec6cb75f87c28c19d@o4512002933522432.ingest.us.sentry.io/4512002943942656';
}
