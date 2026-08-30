import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/providers.dart';
import '../data/supabase_family_repository.dart';
import '../domain/family_repository.dart';

final familyRepositoryProvider = Provider<FamilyRepository>(
  (ref) => SupabaseFamilyRepository(ref.watch(supabaseClientProvider)),
);

/// Família do usuário logado. null = sem família (ou sem login).
final familyProvider = FutureProvider<FamilyGroup?>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return null;
  return ref.watch(familyRepositoryProvider).getMyFamily();
});

/// Membros da família atual. Lista vazia se não houver família.
final familyMembersProvider = FutureProvider<List<FamilyMember>>((ref) async {
  final family = await ref.watch(familyProvider.future);
  if (family == null) return [];
  return ref.watch(familyRepositoryProvider).getMembers();
});

/// Id do usuário logado — usado para decidir se ele é o dono na UI.
final currentUserIdProvider = Provider<String?>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(supabaseClientProvider).auth.currentUser?.id;
});
