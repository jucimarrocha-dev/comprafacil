import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../providers.dart';

/// Bottom sheet para adicionar item, com autocomplete por histórico.
Future<void> showAddItemSheet(BuildContext context, String listId) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: AddItemSheet(listId: listId),
    ),
  );
}

class AddItemSheet extends ConsumerStatefulWidget {
  const AddItemSheet({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends ConsumerState<AddItemSheet> {
  final _qtyController = TextEditingController(text: '1');
  final _noteController = TextEditingController();

  String _name = '';
  Product? _selectedProduct;
  String? _categoryId;
  bool _saving = false;

  @override
  void dispose() {
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).value ?? const [];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Adicionar item',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Autocomplete<Product>(
            displayStringForOption: (p) => p.name,
            optionsBuilder: (value) async {
              _name = value.text;
              _selectedProduct = null;
              if (value.text.length < 2) return const Iterable.empty();
              return ref
                  .read(productRepositoryProvider)
                  .search(value.text);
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
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _qtyController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Qtd.'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  value: _categoryId,
                  decoration: const InputDecoration(labelText: 'Categoria'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Automática'),
                    ),
                    for (final c in categories)
                      DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text('${c.icon} ${c.name}'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteController,
            decoration: const InputDecoration(
              labelText: 'Observação (opcional)',
              hintText: 'Ex.: marca X, se tiver promoção',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar'),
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
    await ref.read(shoppingListRepositoryProvider).addItem(
          listId: widget.listId,
          productName: name,
          productId: _selectedProduct?.id,
          categoryId: _categoryId,
          quantity: qty,
          note: _noteController.text.trim().isEmpty
              ? null
              : _noteController.text.trim(),
        );
    if (mounted) Navigator.pop(context);
  }
}
