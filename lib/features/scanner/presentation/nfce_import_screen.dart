import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/currency.dart';
import '../../shopping_list/presentation/providers.dart';
import '../data/nfce_parse_service.dart';
import '../data/off_category_mapper.dart';

/// Confere/edita os itens de um cupom fiscal antes de importar pra lista.
/// O cupom já foi uma compra que aconteceu -- os itens entram direto
/// marcados e com o preço pago (não é uma lista pra fazer, é um registro
/// do que já foi feito).
class NfceImportScreen extends ConsumerStatefulWidget {
  const NfceImportScreen({
    super.key,
    required this.listId,
    required this.receipt,
  });

  final String listId;
  final NfceParsedReceipt receipt;

  @override
  ConsumerState<NfceImportScreen> createState() => _NfceImportScreenState();
}

class _ImportRow {
  _ImportRow(this.item, {this.categoryId});
  final NfceParsedItem item;
  bool selected = true;
  String? categoryId;
}

class _NfceImportScreenState extends ConsumerState<NfceImportScreen> {
  late final List<_ImportRow> _rows = [
    for (final item in widget.receipt.items)
      _ImportRow(
        item,
        categoryId:
            (item.name == null) ? null : mapProductNameToCategory(item.name!),
      ),
  ];
  bool _importing = false;

  double get _selectedTotal => _rows
      .where((r) => r.selected)
      .fold<double>(0, (sum, r) => sum + _lineTotal(r.item));

  double _lineTotal(NfceParsedItem item) =>
      item.total ?? (item.unitPrice ?? 0) * (item.quantity ?? 1);

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(categoriesProvider).value ?? const <Category>[];
    final selectedCount = _rows.where((r) => r.selected).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Importar cupom fiscal')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.receipt.storeName ?? 'Mercado não identificado',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (widget.receipt.storeCnpj != null)
                  Text(
                    'CNPJ: ${widget.receipt.storeCnpj}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                const SizedBox(height: 4),
                Text('$selectedCount de ${_rows.length} itens selecionados'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: _rows.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final row = _rows[i];
                final item = row.item;
                return CheckboxListTile(
                  value: row.selected,
                  onChanged: (v) =>
                      setState(() => row.selected = v ?? false),
                  title: Text(item.name ?? '(sem nome)'),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_formatQty(item.quantity)} ${item.unit ?? ''} '
                            '× ${formatCurrency(item.unitPrice ?? 0)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        DropdownButton<String?>(
                          value: row.categoryId,
                          underline: const SizedBox.shrink(),
                          hint: const Text('Outros', style: TextStyle(fontSize: 13)),
                          items: [
                            for (final c in categories)
                              DropdownMenuItem(
                                value: c.id,
                                child: Text(
                                  '${c.icon} ${c.name}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => row.categoryId = v),
                        ),
                      ],
                    ),
                  ),
                  secondary: Text(
                    formatCurrency(_lineTotal(item)),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total: ${formatCurrency(_selectedTotal)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed:
                        selectedCount == 0 || _importing ? null : _import,
                    icon: _importing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_done),
                    label: Text(
                      'Importar $selectedCount '
                      '${selectedCount == 1 ? "item" : "itens"}',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _import() async {
    setState(() => _importing = true);
    final repo = ref.read(shoppingListRepositoryProvider);
    for (final row in _rows.where((r) => r.selected)) {
      final name = row.item.name?.trim();
      if (name == null || name.isEmpty) continue;
      final quantity = row.item.quantity ?? 1;
      final unitPrice = row.item.unitPrice ??
          (quantity > 0 ? _lineTotal(row.item) / quantity : null);
      await repo.addItem(
        listId: widget.listId,
        productName: name,
        categoryId: row.categoryId,
        quantity: quantity,
        unitPrice: unitPrice,
        checked: true,
      );
    }
    if (!mounted) return;
    Navigator.pop(context, true);
  }
}

String _formatQty(double? q) {
  if (q == null) return '1';
  return q == q.roundToDouble() ? q.toInt().toString() : q.toString();
}
