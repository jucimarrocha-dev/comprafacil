import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/help_button.dart';
import '../../domain/family_repository.dart';
import '../providers.dart';

class FamilyScreen extends ConsumerStatefulWidget {
  const FamilyScreen({super.key});

  @override
  ConsumerState<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends ConsumerState<FamilyScreen> {
  final _nameController = TextEditingController(text: 'Nossa família');
  final _codeController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final familyAsync = ref.watch(familyProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Família & sincronização'),
        actions: const [HelpButton(topic: 'family')],
      ),
      body: familyAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorView(onRetry: () => ref.invalidate(familyProvider)),
        data: (family) => family == null
            ? _buildSetup(context)
            : _buildFamily(context, family),
      ),
    );
  }

  Widget _buildSetup(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Para sincronizar as listas, crie uma família ou entre numa '
          'existente com o código de convite.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Criar família',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nome'),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _loading ? null : _create,
                  icon: const Icon(Icons.add_home_outlined),
                  label: const Text('Criar'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Entrar com código',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextField(
                  controller: _codeController,
                  decoration: const InputDecoration(
                    labelText: 'Código de convite',
                    hintText: 'ex.: a1b2c3d4',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _loading ? null : _join,
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('Entrar'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFamily(BuildContext context, FamilyGroup family) {
    final membersAsync = ref.watch(familyMembersProvider);
    final myId = ref.watch(currentUserIdProvider);
    final isOwner =
        membersAsync.value?.any((m) => m.userId == myId && m.isOwner) ??
            false;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Icon(Icons.family_restroom, size: 48),
                const SizedBox(height: 8),
                Text(family.name,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 16),
                Text('Código de convite',
                    style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SelectableText(
                      family.inviteCode,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(letterSpacing: 2),
                    ),
                    IconButton(
                      tooltip: 'Copiar',
                      icon: const Icon(Icons.copy),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: family.inviteCode),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Código copiado!')),
                          );
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Compartilhe este código com quem você quer que veja e '
                  'edite as listas (ex.: sua esposa). A pessoa cria a conta '
                  'dela e usa "Entrar com código".',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (isOwner) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _regenerateCode,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Gerar novo código'),
                  ),
                  Text(
                    'O código atual deixa de funcionar assim que você gerar '
                    'um novo.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Membros', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(top: 4),
          child: membersAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Não foi possível carregar os membros: $e'),
            ),
            data: (members) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final member in members)
                  ListTile(
                    leading: _MemberAvatar(member: member),
                    title: Text(
                      member.userId == myId
                          ? '${member.email} (você)'
                          : member.email,
                    ),
                    subtitle: Text(member.isOwner ? 'Dono' : 'Membro'),
                    trailing: canRemoveMember(
                      viewerIsOwner: isOwner,
                      viewerId: myId ?? '',
                      targetId: member.userId,
                    )
                        ? IconButton(
                            tooltip: 'Remover da família',
                            icon: const Icon(Icons.person_remove_outlined),
                            onPressed:
                                _loading ? null : () => _removeMember(member),
                          )
                        : null,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Card(
          child: ListTile(
            leading: Icon(Icons.cloud_done_outlined),
            title: Text('Sincronização ativa'),
            subtitle: Text(
              'Suas listas, estoque e preços sincronizam automaticamente '
              'com todos os membros.',
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    await _run(() => ref.read(familyRepositoryProvider).createFamily(name));
  }

  Future<void> _join() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) return;
    await _run(() => ref.read(familyRepositoryProvider).joinFamily(code));
  }

  Future<void> _removeMember(FamilyMember member) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Remover membro'),
            content: Text(
              'Remover ${member.email} da família? A pessoa perde acesso '
              'imediato às listas, ao estoque e ao histórico de preços.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Remover'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    await _run(
      () => ref.read(familyRepositoryProvider).removeMember(member.userId),
    );
  }

  Future<void> _regenerateCode() async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Gerar novo código'),
            content: const Text(
              'O código de convite atual deixa de funcionar imediatamente. '
              'Quem ainda não entrou com ele vai precisar do novo código.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Gerar novo código'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    await _run(
      () => ref.read(familyRepositoryProvider).regenerateInviteCode(),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _loading = true);
    try {
      await action();
      ref.invalidate(familyProvider);
      ref.invalidate(familyMembersProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}

/// Avatar do membro: foto de perfil se houver, senão a inicial do e-mail.
class _MemberAvatar extends ConsumerWidget {
  const _MemberAvatar({required this.member});

  final FamilyMember member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(avatarBytesProvider(member.userId)).value;
    return CircleAvatar(
      backgroundImage: bytes != null ? MemoryImage(bytes) : null,
      child: bytes == null
          ? Text(member.email.isNotEmpty ? member.email[0].toUpperCase() : '?')
          : null,
    );
  }
}
