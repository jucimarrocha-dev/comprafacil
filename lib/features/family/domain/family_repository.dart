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

abstract interface class FamilyRepository {
  /// Família do usuário logado (null se ainda não tem).
  Future<FamilyGroup?> getMyFamily();

  Future<FamilyGroup> createFamily(String name);

  /// Entra numa família existente pelo código de convite.
  Future<FamilyGroup> joinFamily(String inviteCode);
}
