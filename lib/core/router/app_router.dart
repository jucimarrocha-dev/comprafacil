import 'package:go_router/go_router.dart';

import '../../features/budget/presentation/screens/budget_screen.dart';
import '../../features/reports/presentation/screens/report_screen.dart';
import '../../features/inventory/presentation/screens/inventory_screen.dart';
import '../../features/shopping_list/presentation/screens/list_detail_screen.dart';
import '../../features/shopping_list/presentation/screens/lists_screen.dart';
import '../../features/shopping_list/presentation/screens/shopping_mode_screen.dart';

final appRouter = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const ListsScreen()),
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
