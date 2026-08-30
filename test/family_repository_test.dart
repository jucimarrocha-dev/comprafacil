import 'package:comprafacil/features/family/domain/family_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('canRemoveMember', () {
    test('dono pode remover outro membro', () {
      expect(
        canRemoveMember(
          viewerIsOwner: true,
          viewerId: 'owner-1',
          targetId: 'member-2',
        ),
        isTrue,
      );
    });

    test('dono não pode remover a si mesmo', () {
      expect(
        canRemoveMember(
          viewerIsOwner: true,
          viewerId: 'owner-1',
          targetId: 'owner-1',
        ),
        isFalse,
      );
    });

    test('membro comum não pode remover ninguém', () {
      expect(
        canRemoveMember(
          viewerIsOwner: false,
          viewerId: 'member-2',
          targetId: 'member-3',
        ),
        isFalse,
      );
    });

    test('membro comum não pode remover o dono', () {
      expect(
        canRemoveMember(
          viewerIsOwner: false,
          viewerId: 'member-2',
          targetId: 'owner-1',
        ),
        isFalse,
      );
    });
  });

  group('FamilyMember', () {
    test('isOwner reflete o campo role', () {
      final owner = FamilyMember(
        userId: 'u1',
        email: 'a@a.com',
        role: 'owner',
        joinedAt: DateTime(2026),
      );
      final member = FamilyMember(
        userId: 'u2',
        email: 'b@b.com',
        role: 'member',
        joinedAt: DateTime(2026),
      );
      expect(owner.isOwner, isTrue);
      expect(member.isOwner, isFalse);
    });
  });
}
