import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/providers.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/budget/presentation/screens/budget_screen.dart';
import '../../features/family/presentation/screens/family_screen.dart';
import '../../features/home/home_shell.dart';
import '../../core/legal/legal_texts.dart';
import '../../features/inventory/presentation/screens/inventory_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/reminders/presentation/screens/reminders_screen.dart';
import '../../features/reports/presentation/screens/report_screen.dart';
import '../../features/shopping_list/presentation/screens/history_screen.dart';
import '../../features/shopping_list/presentation/screens/list_detail_screen.dart';
import '../../features/shopping_list/presentation/screens/shopping_mode_screen.dart';
import '../../features/support/presentation/support_screen.dart';

/// Router recriado quando login/offline mudam (perda de pilha aceitável
/// nesses eventos raros).
///
/// `sessionProvider` reemite um `Session` NOVO a cada refresh de token do
/// Supabase (padrão a cada ~1h) -- mesmo sendo o mesmo usuário logado.
/// Observar o objeto Session direto (em vez de só se mudou de logado/
/// deslogado) recriava o GoRouter inteiro a cada refresh, destruindo
/// qualquer navegação imperativa em andamento (diálogo, tela empurrada via
/// Navigator.push) -- foi exatamente o que travava a importação de cupom
/// fiscal no meio (fluxo mais longo do app, mais chance de pegar um
/// refresh no meio). `.select()` faz o watch só reagir quando o BOOLEANO
/// muda, não a cada novo objeto Session.
final appRouterProvider = Provider<GoRouter>((ref) {
  final loggedIn = ref.watch(sessionProvider.select((s) => s != null));
  final offline = ref.watch(offlineModeProvider);
  final onboarded = ref.watch(onboardingSeenProvider);

  return GoRouter(
    redirect: (context, state) {
      // Primeira abertura: onboarding antes de tudo.
      if (!onboarded) {
        return state.matchedLocation == '/onboarding' ? null : '/onboarding';
      }
      if (state.matchedLocation == '/onboarding') return '/';

      final atLogin = state.matchedLocation == '/login';
      if (!loggedIn && !offline) return atLogin ? null : '/login';
      if (atLogin && (loggedIn || offline)) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomeShell()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/family',
        builder: (context, state) => const FamilyScreen(),
      ),
      GoRoute(
        path: '/inventory',
        builder: (context, state) => const InventoryScreen(),
      ),
      GoRoute(
        path: '/budget',
        builder: (context, state) => const BudgetScreen(),
      ),
      GoRoute(
        path: '/reports',
        builder: (context, state) => const ReportScreen(),
      ),
      GoRoute(
        path: '/reminders',
        builder: (context, state) => const RemindersScreen(),
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const HistoryScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/support',
        builder: (context, state) => const SupportScreen(),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const LegalScreen(
          title: kPrivacyPolicyTitle,
          body: kPrivacyPolicy,
        ),
      ),
      GoRoute(
        path: '/terms',
        builder: (context, state) =>
            const LegalScreen(title: kTermsTitle, body: kTerms),
      ),
      GoRoute(
        path: '/list/:id',
        builder: (context, state) =>
            ListDetailScreen(listId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'shopping',
            builder: (context, state) =>
                ShoppingModeScreen(listId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
});
