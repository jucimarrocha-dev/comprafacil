import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../domain/family_repository.dart';

class SupabaseFamilyRepository implements FamilyRepository {
  SupabaseFamilyRepository(this._client);

  final SupabaseClient _client;

  FamilyGroup _from(Map<String, dynamic> row) => FamilyGroup(
        id: row['id'] as String,
        name: row['name'] as String,
        inviteCode: row['invite_code'] as String,
      );

  @override
  Future<FamilyGroup?> getMyFamily() async {
    // RLS já limita às famílias das quais sou membro.
    final rows =
        await _client.from('families').select('id, name, invite_code').limit(1);
    if (rows.isEmpty) return null;
    return _from(rows.first);
  }

  @override
  Future<FamilyGroup> createFamily(String name) async {
    final id = const Uuid().v4();
    // Insert sem .select(): o trigger torna o criador membro (owner)
    // e só depois conseguimos ler a linha.
    await _client.from('families').insert({'id': id, 'name': name});
    final row = await _client
        .from('families')
        .select('id, name, invite_code')
        .eq('id', id)
        .single();
    return _from(row);
  }

  @override
  Future<FamilyGroup> joinFamily(String inviteCode) async {
    await _client.rpc(
      'join_family',
      params: {'code': inviteCode.trim().toLowerCase()},
    );
    final family = await getMyFamily();
    if (family == null) {
      throw StateError('Não foi possível entrar na família.');
    }
    return family;
  }

  @override
  Future<List<FamilyMember>> getMembers() async {
    final rows = await _client.rpc('my_family_members') as List<dynamic>;
    final members = rows
        .cast<Map<String, dynamic>>()
        .map(
          (r) => FamilyMember(
            userId: r['user_id'] as String,
            email: r['email'] as String? ?? '(sem e-mail)',
            role: r['role'] as String,
            joinedAt: DateTime.parse(r['joined_at'] as String),
          ),
        )
        .toList()
      ..sort((a, b) {
        if (a.isOwner != b.isOwner) return a.isOwner ? -1 : 1;
        return a.joinedAt.compareTo(b.joinedAt);
      });
    return members;
  }

  @override
  Future<void> removeMember(String userId) => _client.rpc(
        'remove_family_member',
        params: {'target_user_id': userId},
      );

  @override
  Future<String> regenerateInviteCode() async {
    final result = await _client.rpc('regenerate_invite_code');
    return result as String;
  }
}
