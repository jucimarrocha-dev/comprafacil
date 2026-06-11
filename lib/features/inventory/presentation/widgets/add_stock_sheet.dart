import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../shopping_list/presentation/providers.dart';
import '../providers.dart';

/// Adicionar item ao estoque manualmente.
Future<void> showAddStockSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: const AddStockSheet(),
    ),
  );
}

class AddStockSheet extends ConsumerStatefulWidget {
  const AddStockSheet({super.key});

  @override
  ConsumerState<AddStockSheet> createState() => _AddStockSheetState();
}

class _AddStockSheetState extends ConsumerState<AddStockSheet> {
  final _qtyController = TextEditingController(text: '1');
  final _minController = TextEditingController(text: '1');

  String _name = '';
  Product? _selectedProduct;
  bool _saving = false;

  @override
  void dispose() {
    _qtyController.dispose();
    _minController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Adicionar ao estoque',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Autocomplete<Product>(
            displayStringForOption: (p) => p.name,
            optionsBuilder: (value) async {
              _name = value.text;
              _selectedProduct = null;
              if (value.text.length < 2) return const Iterable.empty();
              return ref.read(productRepositoryProvider).search(value.text);
            },
            onSelected: (p) => setState(() {
              _selectedProduct = p;
              _name = p.name;
            }),
            fieldViewBuilder:
                (context, controller, focusNode, onFieldSubmitted) =>
                    TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Produto',
                hintText: 'Ex.: Arroz 5kg',
              ),
              onChanged: (v) => _name = v,
              onSubmitted: (_) => onFieldSubmitted(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _qtyController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: 'Quantidade'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _minController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Mínimo (alerta)',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar ao estoque'),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final name = _name.trim();
    if (name.isEmpty) return;
    setState(() => _saving = true);
    final qty =
        double.tryParse(_qtyController.text.replaceAll(',', '.')) ?? 1;
    final min =
        double.tryParse(_minController.text.replaceAll(',', '.')) ?? 1;

    final product = _selectedProduct ??
        await ref
            .read(productRepositoryProvider)
            .getOrCreateProduct(name: name);
    await ref
        .read(inventoryRepositoryProvider)
        .addStock(product.id, qty, minQuantity: min);
    if (mounted) Navigator.pop(context);
  }
}
