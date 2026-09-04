import 'package:flutter/material.dart';

/// Pergunta o mercado ao concluir a compra.
/// Retorna null se cancelado; (true, store) se confirmado (store pode ser '').
///
/// [nearbyStoresFuture], se passado, resolve pros nomes dos mercados
/// conhecidos perto da posição atual (mais perto primeiro) — o diálogo já
/// abre, e os chips aparecem quando chegam (não trava esperando GPS).
/// Só sugere, nunca preenche sozinho: localização aproximada erra endereço
/// vizinho com facilidade, quem escolhe é o usuário.
Future<(bool, String)?> showConcludeDialog(
  BuildContext context,
  List<String> recentStores, {
  Future<List<String>>? nearbyStoresFuture,
}) {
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
          if (nearbyStoresFuture != null)
            FutureBuilder<List<String>>(
              future: nearbyStoresFuture,
              builder: (context, snapshot) {
                final nearby = snapshot.data ?? const <String>[];
                if (nearby.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Perto de você',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final store in nearby)
                            ActionChip(
                              label: Text(store),
                              onPressed: () => controller.text = store,
                            ),
                        ],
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
