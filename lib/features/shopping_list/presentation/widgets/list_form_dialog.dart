import 'package:flutter/material.dart';

import '../../../../core/utils/currency.dart';

class ListFormResult {
  const ListFormResult(this.name, this.budget);

  final String name;
  final double? budget;
}

/// Dialog de criar/editar lista (nome + valor previsto).
Future<ListFormResult?> showListFormDialog(
  BuildContext context, {
  String? initialName,
  double? initialBudget,
}) {
  final nameController = TextEditingController(text: initialName);
  final budgetController = TextEditingController(
    text: initialBudget?.toStringAsFixed(2).replaceAll('.', ',') ?? '',
  );

  return showDialog<ListFormResult>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(initialName == null ? 'Nova lista' : 'Editar lista'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nameController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Nome',
              hintText: 'Compra do mês',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: budgetController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Valor previsto (opcional)',
              prefixText: r'R$ ',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final name = nameController.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(
              context,
              ListFormResult(name, parseCurrency(budgetController.text)),
            );
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}
