import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../core/database/models.dart';
import '../../../../core/utils/currency.dart';
import '../providers.dart';
import '../widgets/add_item_sheet.dart';
import '../widgets/budget_bar.dart';
import '../widgets/price_dialog.dart';

/// Modo Mercado: tela simplificada para usar com o carrinho na mão.
/// Fonte grande, agrupado por corredor, comprados recolhidos ao final.
/// A tela fica SEMPRE LIGADA enquanto este modo está aberto.
class ShoppingModeScreen extends ConsumerStatefulWidget {
  const ShoppingModeScreen({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<ShoppingModeScreen> createState() =>
      _ShoppingModeScreenState();
}

class _ShoppingModeScreenState extends ConsumerState<ShoppingModeScreen> {
  String get listId => widget.listId;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable(); // não deixa a tela apagar no mercado
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(listProvider(listId)).value;
    final items =
        ref.watch(listItemsProvider(listId)).value ?? const <ItemWithProduct>[];

    final pending = items.where((e) => !e.item.isChecked).toList();
    final done = items.where((e) => e.item.isChecked).toList();
    final spent = done.fold<double>(0, (sum, e) => sum + e.lineTotal);

    return Scaffold(
      appBar: AppBar(
        title: Text('🛒 ${list?.name ?? ''}'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          BudgetBar(spent: spent, budget: list?.budget),
          const Divider(height: 1),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('Lista vazia.'))
                : ListView(
                    padding: const EdgeInsets.only(bottom: 88),
                    children: [
                      ..._grouped(context, ref, pending),
                      if (done.isNotEmpty)
                        ExpansionTile(
                          title: Text(
                            'Comprados (${done.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          initiallyExpanded: pending.isEmpty,
                          children: [
                            for (final e in done)
                              _BigItemTile(entry: e, listId: listId),
                          ],
                        ),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddItemSheet(context, listId),
        child: const Icon(Icons.add),
      ),
    );
  }

  List<Widget> _grouped(
    BuildContext context,
    WidgetRef ref,
    List<ItemWithProduct> pending,
  ) {
    final widgets = <Widget>[];
    String? lastCategoryId;
    for (final e in pending) {
      if (e.category?.id != lastCategoryId) {
        lastCategoryId = e.category?.id;
        widgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              '${e.category?.icon ?? '🛒'} ${e.category?.name ?? 'Outros'}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        );
      }
      widgets.add(_BigItemTile(entry: e, listId: listId));
    }
    return widgets;
  }
}

class _BigItemTile extends ConsumerWidget {
  const _BigItemTile({required this.entry, required this.listId});

  final ItemWithProduct entry;
  final String listId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = entry.item;
    final checked = item.isChecked;
    final qtyLabel = item.quantity == 1
        ? ''
        : ' x${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2)}';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(
        checked ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 36,
        color: checked ? Colors.green : null,
      ),
      title: Text(
        '${entry.product.name}$qtyLabel',
        style: TextStyle(
          fontSize: 20,
          decoration: checked ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: item.note != null && item.note!.isNotEmpty
          ? Text(item.note!, style: const TextStyle(fontSize: 14))
          : null,
      trailing: item.unitPrice != null && item.unitPrice! > 0
          ? Text(
              formatCurrency(entry.lineTotal),
              style: const TextStyle(fontSize: 16),
            )
          : null,
      onTap: () => _toggle(context, ref),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(shoppingListRepositoryProvider);
    final item = entry.item;

    if (item.isChecked) {
      await repo.toggleItem(item.id, checked: false);
      return;
    }

    // Pré-preenche com o preço já informado ou o último preço pago.
    final initialPrice = item.unitPrice ??
        await ref
            .read(productRepositoryProvider)
            .lastPrice(entry.product.id);
    if (!context.mounted) return;

    final result = await showPriceDialog(
      context,
      productName: entry.product.name,
      initialPrice: initialPrice,
      initialQuantity: item.quantity,
    );
    if (result == null) return;
    HapticFeedback.lightImpact();
    await repo.toggleItem(
      item.id,
      checked: true,
      unitPrice: result.price > 0 ? result.price : null,
      quantity: result.quantity,
    );
  }
}
