import 'package:flutter/material.dart';

/// Pergunta o mercado ao concluir a compra.
/// Retorna null se cancelado; (true, store) se confirmado (store pode ser '').
Future<(bool, String)?> showConcludeDialog(
  BuildContext context,
  List<String> recentStores,
) {
  final controller = TextEditingController();

  return showDialog<(bool, String)>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Concluir compra'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Em qual mercado foi a compra? (opcional — alimenta o '
            'comparador de preços)',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Mercado',
              hintText: 'Ex.: Atacadão',
            ),
          ),
          if (recentStores.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final store in recentStores)
                  ActionChip(
                    label: Text(store),
                    onPressed: () => controller.text = store,
                  ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, (true, controller.text.trim())),
          child: const Text('Concluir'),
        ),
      ],
    ),
  );
}
