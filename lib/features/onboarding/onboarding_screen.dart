import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prefs.dart';

/// Já viu o onboarding? (persistido)
class OnboardingSeenNotifier extends Notifier<bool> {
  static const _key = 'onboardingSeen';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  void markSeen() {
    state = true;
    ref.read(sharedPreferencesProvider).setBool(_key, true);
  }
}

final onboardingSeenProvider =
    NotifierProvider<OnboardingSeenNotifier, bool>(OnboardingSeenNotifier.new);

/// Uma tela só, direto ao ponto. O carrossel de 3 slides que existia
/// antes vendia recursos que a pessoa ainda não tinha o problema de
/// precisar — e por isso era esquecido em minutos. O que orienta de
/// verdade é o botão "Como faço?" em cada tela, no momento em que a
/// dúvida existe. Aqui só o essencial: criar a primeira lista.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/icon/logo_novo.png',
                width: 96,
                height: 96,
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.checklist,
                  size: 44,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'Bem-vindo(a) ao\nLista Fácil',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Text(
                'Sua lista de compras, sincronizada com a família em '
                'tempo real. Toque em "Nova lista" para começar — o '
                'resto você descobre no caminho, com o "Como faço?" '
                'em qualquer tela.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 36),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: () =>
                      ref.read(onboardingSeenProvider.notifier).markSeen(),
                  child: const Text('Vamos lá 🛒'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
