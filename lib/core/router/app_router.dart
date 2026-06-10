import 'package:go_router/go_router.dart';

import '../../features/shopping_list/presentation/screens/list_detail_screen.dart';
import '../../features/shopping_list/presentation/screens/lists_screen.dart';

final appRouter = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const ListsScreen()),
    GoRoute(
      path: '/list/:id',
      builder: (context, state) =>
          ListDetailScreen(listId: state.pathParameters['id']!),
    ),
  ],
);
