import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/models.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/help_button.dart';
import '../../../shopping_list/presentation/providers.dart';
import '../providers.dart';
import '../widgets/add_stock_sheet.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inventory = ref.watch(inventoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Estoque doméstico'),
        actions: const [HelpButton(topic: 'inventory')],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Adicionar ao estoque',
        onPressed: () => showAddStockSheet(context),
        child: const Icon(Icons.add),
      ),
      body: inventory.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorView(onRetry: () => ref.invalidate(inventoryProvider)),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Estoque vazio.\n\nAo concluir uma compra, os itens '
                  'comprados entram aqui automaticamente.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final low = items.where((e) => e.isLow).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              if (low.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    '⚠ Acabando (${low.length})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              for (final e in low) _InventoryTile(entry: e),
              if (low.isNotEmpty) const Divider(),
              for (final e in items.where((e) => !e.isLow))
                _InventoryTile(entry: e),
            ],
          );
        },
      ),
    );
  }
}

class _InventoryTile extends ConsumerWidget {
  const _InventoryTile({required this.entry});

  final InventoryWithProduct entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(inventoryRepositoryProvider);
    final item = entry.item;

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Theme.of(context).colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) {
        repo.removeFromInventory(item.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${entry.product.name} removido do estoque'),
          ),
        );
      },
      child: ListTile(
      leading: Text(
        entry.category?.icon ?? '🛒',
        style: const TextStyle(fontSize: 24),
      ),
      title: Text(entry.product.name),
      subtitle: Text(
        'Mínimo: ${_fmt(item.minQuantity)}'
        '${entry.isLow ? '  •  acabando!' : ''}',
        style: entry.isLow
            ? TextStyle(color: Theme.of(context).colorScheme.error)
            : null,
      ),
      onTap: () => _editMin(context, ref),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (entry.isLow)
            IconButton(
              tooltip: 'Adicionar à próxima compra',
              icon: const Icon(Icons.add_shopping_cart),
              color: Theme.of(context).colorScheme.primary,
              onPressed: () => _addToNextList(context, ref),
            ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () => repo.adjustQuantity(item.id, -1),
          ),
          SizedBox(
            width: 32,
            child: Text(
              _fmt(item.quantity),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => repo.adjustQuantity(item.id, 1),
          ),
        ],
      ),
      ),
    );
  }

  String _fmt(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  Future<void> _editMin(BuildContext context, WidgetRef ref) async {
    final controller =
        TextEditingController(text: _fmt(entry.item.minQuantity));
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(entry.product.name),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Quantidade mínima (alerta de "acabando")',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              double.tryParse(controller.text.replaceAll(',', '.')),
            ),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (value != null) {
      await ref
          .read(inventoryRepositoryProvider)
          .setMinQuantity(entry.item.id, value);
    }
  }

  /// Adiciona o produto à lista em planejamento mais recente
  /// (ou cria a lista "Próxima compra").
  Future<void> _addToNextList(BuildContext context, WidgetRef ref) async {
    final listRepo = ref.read(shoppingListRepositoryProvider);
    final lists = await listRepo.watchLists().first;
    final target = lists
        .where((l) => l.status == ListStatus.planning)
        .firstOrNull;
    final listId = target?.id ??
        await listRepo.createList(name: 'Próxima compra');
    await listRepo.addItem(
      listId: listId,
      productName: entry.product.name,
      productId: entry.product.id,
      quantity: 1,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${entry.product.name} adicionado a '
            '"${target?.name ?? 'Próxima compra'}"',
          ),
        ),
      );
    }
  }
}
