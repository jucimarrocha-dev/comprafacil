import 'package:flutter/material.dart';

import '../../../../core/utils/currency.dart';

/// Pergunta preço E quantidade ao marcar um item como comprado
/// (na gôndola você decide levar 3 em vez de 2).
/// Retorna null se cancelado.
Future<({double price, double quantity})?> showPriceDialog(
  BuildContext context, {
  required String productName,
  double? initialPrice,
  double initialQuantity = 1,
}) {
  final priceController = TextEditingController(
    text: initialPrice?.toStringAsFixed(2).replaceAll('.', ',') ?? '',
  );
  final qtyController = TextEditingController(
    text: initialQuantity.toStringAsFixed(
      initialQuantity % 1 == 0 ? 0 : 2,
    ),
  );

  ({double price, double quantity}) result() => (
        price: parseCurrency(priceController.text) ?? 0,
        quantity: double.tryParse(
              qtyController.text.replaceAll(',', '.'),
            ) ??
            initialQuantity,
      );

  return showDialog<({double price, double quantity})>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(productName),
      content: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: priceController,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Preço unit.',
                prefixText: r'R$ ',
              ),
              onSubmitted: (_) => Navigator.pop(context, result()),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: TextField(
              controller: qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Qtd.'),
              onSubmitted: (_) => Navigator.pop(context, result()),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(
            context,
            (price: 0.0, quantity: result().quantity),
          ),
          child: const Text('Sem preço'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, result()),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
