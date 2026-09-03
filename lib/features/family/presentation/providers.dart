import 'dart:typed_data';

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

/// Bytes da foto de perfil de um usuário (null = sem foto, ou erro —
/// nesse caso a UI cai no avatar com a inicial do e-mail).
final avatarBytesProvider =
    FutureProvider.family<Uint8List?, String>((ref, userId) async {
  try {
    return await ref
        .watch(supabaseClientProvider)
        .storage
        .from('avatars')
        .download('$userId.jpg');
  } catch (_) {
    return null;
  }
});
