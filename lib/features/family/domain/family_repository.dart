class FamilyGroup {
  const FamilyGroup({
    required this.id,
    required this.name,
    required this.inviteCode,
  });

  final String id;
  final String name;
  final String inviteCode;
}

class FamilyMember {
  const FamilyMember({
    required this.userId,
    required this.email,
    required this.role,
    required this.joinedAt,
  });

  final String userId;
  final String email;
  final String role; // 'owner' | 'member'
  final DateTime joinedAt;

  bool get isOwner => role == 'owner';
}

/// Só o dono remove, e não pode remover a si mesmo (evita família órfã).
bool canRemoveMember({
  required bool viewerIsOwner,
  required String viewerId,
  required String targetId,
}) =>
    viewerIsOwner && viewerId != targetId;

abstract interface class FamilyRepository {
  /// Família do usuário logado (null se ainda não tem).
  Future<FamilyGroup?> getMyFamily();

  Future<FamilyGroup> createFamily(String name);

  /// Entra numa família existente pelo código de convite.
  Future<FamilyGroup> joinFamily(String inviteCode);

  /// Membros da família atual — dono primeiro, depois por ordem de entrada.
  Future<List<FamilyMember>> getMembers();

  /// Remove um membro. Só o dono pode chamar; o servidor recusa qualquer
  /// outra chamada e recusa remover o próprio dono.
  Future<void> removeMember(String userId);

  /// Gera um novo código de convite, invalidando o anterior. Só o dono.
  Future<String> regenerateInviteCode();
}
