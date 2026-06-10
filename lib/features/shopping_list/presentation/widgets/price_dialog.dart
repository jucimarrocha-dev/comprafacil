import 'package:flutter/material.dart';

import '../../../../core/utils/currency.dart';

/// Pergunta o preço unitário ao marcar um item como comprado.
/// Retorna null se cancelado; retorna o valor (pode ser 0) se confirmado.
Future<double?> showPriceDialog(
  BuildContext context, {
  required String productName,
  double? initialPrice,
}) {
  final controller = TextEditingController(
    text: initialPrice?.toStringAsFixed(2).replaceAll('.', ',') ?? '',
  );

  return showDialog<double>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(productName),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Preço unitário',
          prefixText: r'R$ ',
        ),
        onSubmitted: (v) => Navigator.pop(context, parseCurrency(v) ?? 0),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, 0.0),
          child: const Text('Sem preço'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, parseCurrency(controller.text) ?? 0),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
