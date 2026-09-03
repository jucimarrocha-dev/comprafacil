import 'package:flutter/material.dart';

/// Pergunta o mercado ao concluir a compra.
/// Retorna null se cancelado; (true, store) se confirmado (store pode ser '').
///
/// [suggestionFuture], se passado, resolve pro nome do mercado conhecido
/// mais próximo da posição atual — o diálogo já abre, e a sugestão
/// preenche o campo assim que chega (não trava a abertura esperando GPS).
Future<(bool, String)?> showConcludeDialog(
  BuildContext context,
  List<String> recentStores, {
  Future<String?>? suggestionFuture,
}) {
  final controller = TextEditingController();
  var suggestionApplied = false;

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
          if (suggestionFuture != null)
            FutureBuilder<String?>(
              future: suggestionFuture,
              builder: (context, snapshot) {
                final suggestion = snapshot.data;
                if (suggestion != null &&
                    !suggestionApplied &&
                    controller.text.isEmpty) {
                  suggestionApplied = true;
                  // Mexer no controller durante o build do FutureBuilder
                  // dispara assert — adia pro fim do frame.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    controller.text = suggestion;
                  });
                }
                if (suggestion == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Perto de "$suggestion" — já preenchemos pra '
                          'você.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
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
