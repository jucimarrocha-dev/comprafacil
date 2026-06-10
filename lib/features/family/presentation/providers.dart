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
