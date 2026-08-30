import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/env.dart';
import '../providers.dart';

/// Para onde o link de confirmação de e-mail deve apontar.
///
/// Precisa bater exatamente com três lugares:
///   1. o `intent-filter` em android/app/src/main/AndroidManifest.xml
///   2. Supabase → Authentication → URL Configuration → Redirect URLs
///   3. aqui
///
/// Sem isto o Supabase cai no Site URL padrão (`http://localhost:3000`) e
/// o link do e-mail não leva a lugar nenhum no celular.
const kEmailRedirectUrl = 'com.jucimar.comprafacil://login-callback';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSignUp = false;
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  /// Cadastro feito, aguardando o clique no link do e-mail. Enquanto isso
  /// não há sessão — sem este aviso a tela ficava parada, sem explicação.
  String? _aguardandoConfirmacao;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/icon/logo_novo.png',
                    width: 120,
                    height: 120,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Lista Fácil',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                Text(
                  _isSignUp
                      ? 'Crie sua conta para sincronizar com a família'
                      : 'Entre para sincronizar com a família',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'E-mail'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Senha (mín. 6)',
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword
                          ? 'Mostrar senha'
                          : 'Ocultar senha',
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                if (_aguardandoConfirmacao != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Confirme seu e-mail',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Enviamos um link para $_aguardandoConfirmacao. '
                            'Abra o e-mail no celular e toque no link — '
                            'ele abre o app já conectado.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isSignUp ? 'Criar conta' : 'Entrar'),
                ),
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                            _isSignUp = !_isSignUp;
                            _error = null;
                            _aguardandoConfirmacao = null;
                          }),
                  child: Text(
                    _isSignUp
                        ? 'Já tenho conta — entrar'
                        : 'Não tenho conta — criar',
                  ),
                ),
                if (_googleAvailable) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _googleLogin,
                    icon: const Icon(Icons.g_mobiledata, size: 28),
                    label: const Text('Entrar com Google'),
                  ),
                ],
                const Divider(height: 32),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _useOffline,
                  icon: const Icon(Icons.cloud_off_outlined),
                  label: const Text('Usar sem conta (só neste aparelho)'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Google nativo: apenas Android/iOS e com o Client ID configurado.
  bool get _googleAvailable =>
      !kIsWeb &&
      (Platform.isAndroid || Platform.isIOS) &&
      Env.googleWebClientId.isNotEmpty;

  Future<void> _useOffline() async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Usar sem conta'),
            content: const Text(
              'Suas listas, estoque e preços ficam só neste aparelho — sem '
              'backup automático e sem sincronizar com mais ninguém. '
              'Desinstalar o app apaga tudo permanentemente.\n\n'
              'Você pode exportar um backup em JSON a qualquer momento '
              '(menu ⋮ → Exportar backup) para não perder os dados.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Continuar sem conta'),
              ),
            ],
          ),
        ) ??
        false;
    if (confirmed) {
      ref.read(offlineModeProvider.notifier).set(true);
    }
  }

  Future<void> _googleLogin() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ok = await signInWithGoogle(ref.read(supabaseClientProvider));
      if (ok) ref.read(offlineModeProvider.notifier).set(false);
      // O redirect do router leva para a home.
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Erro no login Google: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.length < 6) {
      setState(() => _error = 'Informe e-mail e senha com 6+ caracteres.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = ref.read(supabaseClientProvider).auth;
    try {
      if (_isSignUp) {
        final res = await auth.signUp(
          email: email,
          password: password,
          emailRedirectTo: kEmailRedirectUrl,
        );
        // Com "Confirm email" ligado no Supabase, o cadastro NÃO cria
        // sessão: ela só nasce quando o link do e-mail abre o app.
        if (res.session == null) {
          setState(() => _aguardandoConfirmacao = email);
          return;
        }
      } else {
        await auth.signInWithPassword(email: email, password: password);
      }
      ref.read(offlineModeProvider.notifier).set(false);
      // O redirect do router leva para a home.
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Erro inesperado: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}
