import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import '../../../core/backup/backup_service.dart';
import '../../../core/legal/legal_texts.dart';
import '../../auth/presentation/providers.dart';
import '../../family/presentation/providers.dart';
import '../../shopping_list/presentation/providers.dart';

/// Conta e privacidade: dados do usuário, família, sair e excluir conta
/// (exigência da Play Store), além dos textos legais.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _deleting = false;
  bool _uploadingAvatar = false;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final family = ref.watch(familyProvider).value;
    final avatarBytes = session != null
        ? ref.watch(avatarBytesProvider(session.user.id)).value
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Conta e privacidade')),
      body: ListView(
        children: [
          Card(
            child: ListTile(
              leading: InkWell(
                onTap: session == null || _uploadingAvatar
                    ? null
                    : _pickAndUploadAvatar,
                customBorder: const CircleBorder(),
                child: Stack(
                  children: [
                    CircleAvatar(
                      backgroundImage: avatarBytes != null
                          ? MemoryImage(avatarBytes)
                          : null,
                      child: avatarBytes == null
                          ? Icon(
                              session != null
                                  ? Icons.person
                                  : Icons.cloud_off_outlined,
                            )
                          : null,
                    ),
                    if (session != null)
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: CircleAvatar(
                          radius: 9,
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          child: _uploadingAvatar
                              ? const Padding(
                                  padding: EdgeInsets.all(2),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.camera_alt,
                                  size: 11,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                  ],
                ),
              ),
              title: Text(session?.user.email ?? 'Usando sem conta'),
              subtitle: Text(
                session != null
                    ? (family != null
                        ? 'Família: ${family.name}'
                        : 'Sem família configurada')
                    : 'Dados apenas neste aparelho',
              ),
            ),
          ),
          if (session == null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Desinstalar o app apaga estes dados',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onErrorContainer,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sem conta, suas listas e seu histórico ficam só '
                        'neste aparelho — sem backup automático. Exporte '
                        'um backup em JSON de vez em quando para não '
                        'perder nada.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color:
                                  Theme.of(context).colorScheme.onErrorContainer,
                            ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _exportBackup,
                        icon: const Icon(Icons.save_alt),
                        label: const Text('Exportar backup agora'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () =>
                    ref.read(offlineModeProvider.notifier).set(false),
                icon: const Icon(Icons.login),
                label: const Text('Entrar / criar conta'),
              ),
            ),
          ],
          if (session != null) ...[
            ListTile(
              leading: const Icon(Icons.family_restroom_outlined),
              title: const Text('Família & sincronização'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/family'),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sair da conta'),
              subtitle: const Text('Os dados locais permanecem no aparelho'),
              onTap: () async {
                await ref.read(supabaseClientProvider).auth.signOut();
                if (context.mounted) context.go('/');
              },
            ),
          ],
          const Divider(height: 32),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Dados',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.settings_backup_restore),
            title: const Text('Restaurar backup'),
            subtitle: const Text('Importa um backup JSON exportado antes'),
            onTap: _restoreBackup,
          ),
          const Divider(height: 32),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Privacidade',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text(kPrivacyPolicyTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/privacy'),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text(kTermsTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/terms'),
          ),
          const Divider(height: 32),
          ListTile(
            leading: Icon(
              Icons.favorite_outline,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text('Ajude o desenvolvedor'),
            subtitle: const Text('Apoie o app com um PIX — opcional 💚'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/support'),
          ),
          if (session != null) ...[
            const Divider(height: 32),
            ListTile(
              leading: _deleting
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.delete_forever_outlined,
                      color: Theme.of(context).colorScheme.error,
                    ),
              title: Text(
                'Excluir minha conta',
                style:
                    TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              subtitle: const Text(
                'Apaga sua conta e todos os seus dados. Irreversível.',
              ),
              onTap: _deleting ? null : _confirmDelete,
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadAvatar() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tirar foto'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Escolher da galeria'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 70,
      );
      if (picked == null) return;

      setState(() => _uploadingAvatar = true);
      final bytes = await picked.readAsBytes();
      await ref.read(supabaseClientProvider).storage.from('avatars').uploadBinary(
            '${session.user.id}.jpg',
            bytes,
            fileOptions:
                const FileOptions(upsert: true, contentType: 'image/jpeg'),
          );
      ref.invalidate(avatarBytesProvider(session.user.id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar a foto: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _exportBackup() async {
    final path =
        await BackupService(ref.read(appDatabaseProvider)).exportToJson();
    if (Platform.isAndroid || Platform.isIOS) {
      // O arquivo fica na pasta privada do app -- inacessível sem ADB/root.
      // Compartilhar é o único jeito de o usuário levar o backup pra algum
      // lugar que ele consegue abrir depois (Downloads, Drive, etc.).
      await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backup salvo em:\n$path'),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  Future<void> _restoreBackup() async {
    final service = BackupService(ref.read(appDatabaseProvider));
    final backups = await service.listBackups();
    if (!mounted) return;
    if (backups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nenhum backup encontrado. Exporte um primeiro '
            '(menu ⋮ → Exportar backup).',
          ),
        ),
      );
      return;
    }

    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Restaurar qual backup?'),
        children: [
          for (final f in backups.take(10))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, f.path),
              child: Row(
                children: [
                  const Icon(Icons.insert_drive_file_outlined, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(f.uri.pathSegments.last)),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;

    try {
      await service.importFromJson(chosen);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Backup restaurado! Dados mesclados por id.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Arquivo de backup inválido ou corrompido.'),
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir conta?'),
        content: const Text(
          'Isso apaga PERMANENTEMENTE:\n\n'
          '• Sua conta e acesso\n'
          '• Listas, estoque, preços e fotos das famílias em que você é '
          'o único membro\n'
          '• Seus lembretes e dispositivos\n\n'
          'Famílias com outros membros continuam existindo para eles. '
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir tudo'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      final client = ref.read(supabaseClientProvider);
      final response = await client.functions.invoke('delete-account');
      if (response.status != 200) {
        throw Exception('Falha no servidor (${response.status})');
      }
      // Limpa tudo que ficou no aparelho e encerra a sessão.
      await ref.read(appDatabaseProvider).wipeAllData();
      await client.auth.signOut();
      ref.read(offlineModeProvider.notifier).set(false);
      if (mounted) {
        context.go('/');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Conta excluída. Até logo! 👋')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível excluir agora. Tente novamente ou contate '
              'o suporte. ($e)',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }
}

/// Tela genérica para textos legais.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Text(body, style: const TextStyle(height: 1.5)),
      ),
    );
  }
}
