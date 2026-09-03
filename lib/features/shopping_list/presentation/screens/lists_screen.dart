import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app.dart';
import '../../../../core/backup/backup_service.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/models.dart';
import '../../../../core/push/push_providers.dart';
import '../../../../core/widget/widget_updater.dart';
import '../../../../core/sync/sync_providers.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/help_button.dart';
import '../../../auth/presentation/providers.dart';
import '../../../family/presentation/providers.dart';
import '../../../inventory/presentation/providers.dart';
import '../../../reminders/presentation/providers.dart';
import '../providers.dart';
import '../widgets/list_form_dialog.dart';

class ListsScreen extends ConsumerWidget {
  const ListsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(listsProvider);
    final session = ref.watch(sessionProvider);
    final family = ref.watch(familyProvider);
    // Inicializa/agenda as notificações de lembretes na abertura.
    ref.watch(reminderSchedulerProvider);
    // Registra o token de push (FCM) quando logado com família.
    ref.watch(pushRegistrarProvider);
    // Arquiva compras concluídas há mais de 24h.
    ref.watch(homeMaintenanceProvider);
    // Mantém o widget de tela inicial atualizado.
    ref.watch(homeWidgetUpdaterProvider);
    final showFamilyBanner =
        session != null && family.hasValue && family.value == null;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false, // logo + nome alinhados à esquerda
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/icon/logo_novo.png',
              width: 32,
              height: 32,
            ),
            const SizedBox(width: 10),
            const Text('Lista Fácil'),
          ],
        ),
        actions: [
          const HelpButton(topic: 'lists'),
          const _SyncIcon(),
          PopupMenuButton<String>(
            onSelected: (action) async {
              switch (action) {
                case 'theme':
                  ref.read(themeModeProvider.notifier).toggle();
                case 'reminders':
                  context.push('/reminders');
                case 'history':
                  context.push('/history');
                case 'family':
                  context.push('/family');
                case 'account':
                  context.push('/profile');
                case 'backup':
                  final path = await BackupService(
                    ref.read(appDatabaseProvider),
                  ).exportToJson();
                  if (Platform.isAndroid || Platform.isIOS) {
                    // O arquivo fica na pasta privada do app -- inacessível
                    // sem ADB/root. Compartilhar é o único jeito de o
                    // usuário levar o backup pra algum lugar que ele
                    // consegue abrir depois (Downloads, Drive, etc.).
                    await SharePlus.instance.share(
                      ShareParams(files: [XFile(path)]),
                    );
                  } else if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Backup salvo em:\n$path'),
                        duration: const Duration(seconds: 6),
                      ),
                    );
                  }
                case 'csv':
                  final path = await BackupService(
                    ref.read(appDatabaseProvider),
                  ).exportPurchasesCsv();
                  if (Platform.isAndroid || Platform.isIOS) {
                    // Abre o compartilhar (WhatsApp, e-mail, Drive...).
                    await SharePlus.instance.share(
                      ShareParams(files: [XFile(path)]),
                    );
                  } else if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Compras exportadas (abra no Excel):\n$path',
                        ),
                        duration: const Duration(seconds: 6),
                      ),
                    );
                  }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                  value: 'reminders', child: Text('Lembretes')),
              const PopupMenuItem(
                  value: 'history', child: Text('Histórico de compras')),
              const PopupMenuItem(
                  value: 'theme', child: Text('Alternar tema')),
              if (session != null)
                const PopupMenuItem(
                  value: 'family',
                  child: Text('Família & sincronização'),
                ),
              const PopupMenuItem(
                  value: 'backup', child: Text('Exportar backup')),
              const PopupMenuItem(
                  value: 'csv', child: Text('Exportar compras (Excel)')),
              const PopupMenuItem(
                  value: 'account', child: Text('Conta e privacidade')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (showFamilyBanner)
            MaterialBanner(
              content: const Text(
                'Crie ou entre numa família para sincronizar as listas.',
              ),
              leading: const Icon(Icons.family_restroom),
              actions: [
                TextButton(
                  onPressed: () => context.push('/family'),
                  child: const Text('Configurar'),
                ),
              ],
            ),
          Expanded(
            child: lists.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  ErrorView(onRetry: () => ref.invalidate(listsProvider)),
              data: (data) => data.isEmpty
                  ? const _EmptyState()
                  : RefreshIndicator(
                      // Puxar para baixo = sincronizar agora.
                      onRefresh: () => ref
                          .read(syncControllerProvider.notifier)
                          .syncNow(),
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        // Respiro para o último item não ficar sob o botão.
                        padding: const EdgeInsets.only(bottom: 96),
                        itemCount: data.length,
                        itemBuilder: (context, i) =>
                            _ListTile(list: data[i]),
                      ),
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'smart',
            tooltip: 'Lista inteligente: estoque acabando + sugestões',
            onPressed: () => _smartList(context, ref),
            child: const Icon(Icons.auto_awesome),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'new',
            onPressed: () => _createList(context, ref),
            icon: const Icon(Icons.add),
            label: const Text('Nova lista'),
          ),
        ],
      ),
    );
  }

  /// Monta a lista com 1 toque: itens acabando no estoque + sugestões
  /// preditivas (frequência de compra).
  Future<void> _smartList(BuildContext context, WidgetRef ref) async {
    final inventory =
        await ref.read(inventoryRepositoryProvider).watchInventory().first;
    final low = inventory.where((e) => e.isLow);

    var suggestions = <PurchaseSuggestion>[];
    try {
      suggestions =
          await ref.read(reminderRepositoryProvider).purchaseSuggestions();
    } catch (_) {}

    // productId → nome (sem duplicar entre as duas fontes)
    final picks = <String, String>{
      for (final e in low) e.product.id: e.product.name,
    };
    for (final s in suggestions) {
      picks.putIfAbsent(s.productId, () => s.name);
    }

    if (picks.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Estoque em dia — nada para sugerir! 🎉'),
          ),
        );
      }
      return;
    }

    final repo = ref.read(shoppingListRepositoryProvider);
    final listId = await repo.createList(
      name: 'Compras ${DateFormat('dd/MM').format(DateTime.now())}',
    );
    for (final entry in picks.entries) {
      await repo.addItem(
        listId: listId,
        productName: entry.value,
        productId: entry.key,
      );
    }
    if (context.mounted) context.go('/list/$listId');
  }

  Future<void> _createList(BuildContext context, WidgetRef ref) async {
    final result = await showListFormDialog(context);
    if (result == null || !context.mounted) return;
    final id = await ref
        .read(shoppingListRepositoryProvider)
        .createList(name: result.name, budget: result.budget);
    if (context.mounted) context.go('/list/$id');
  }
}

/// Ícone de status da sincronização (nuvem).
class _SyncIcon extends ConsumerWidget {
  const _SyncIcon();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncControllerProvider);
    final session = ref.watch(sessionProvider);

    final (IconData icon, String tooltip) = switch (status) {
      SyncStatus.disabled => (
          Icons.cloud_off_outlined,
          session == null ? 'Entrar para sincronizar' : 'Configurar família',
        ),
      SyncStatus.syncing => (Icons.cloud_sync_outlined, 'Sincronizando…'),
      SyncStatus.synced => (Icons.cloud_done_outlined, 'Sincronizado'),
      SyncStatus.error => (
          Icons.cloud_off,
          'Erro de sincronização — toque para tentar de novo',
        ),
    };

    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      onPressed: () {
        if (status == SyncStatus.disabled) {
          if (session == null) {
            ref.read(offlineModeProvider.notifier).set(false);
          } else {
            context.push('/family');
          }
        } else {
          ref.read(syncControllerProvider.notifier).syncNow();
        }
      },
    );
  }
}

class _ListTile extends ConsumerWidget {
  const _ListTile({required this.list});

  final ShoppingList list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(shoppingListRepositoryProvider);
    final isDone = list.status == ListStatus.done;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: Icon(
          isDone ? Icons.check_circle : Icons.shopping_cart_outlined,
          color: isDone ? Colors.green : null,
        ),
        title: Text(list.name),
        subtitle: Text(
          [
            DateFormat('dd/MM/yyyy').format(list.createdAt),
            if (list.budget != null)
              'Previsto: ${formatCurrency(list.budget!)}',
          ].join(' • '),
        ),
        onTap: () => context.go('/list/${list.id}'),
        trailing: PopupMenuButton<String>(
          onSelected: (action) async {
            switch (action) {
              case 'duplicate':
                final newId = await repo.duplicateList(list.id);
                if (context.mounted) context.go('/list/$newId');
              case 'archive':
                await repo.setStatus(list.id, ListStatus.archived);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Movida para o Histórico (menu ⋮)'),
                    ),
                  );
                }
              case 'delete':
                await repo.deleteList(list.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Lista excluída')),
                  );
                }
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
            if (isDone)
              const PopupMenuItem(value: 'archive', child: Text('Arquivar')),
            const PopupMenuItem(value: 'delete', child: Text('Excluir')),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shopping_basket_outlined, size: 72),
          const SizedBox(height: 16),
          Text(
            'Nenhuma lista ainda.\nToque em "Nova lista" para começar.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}
