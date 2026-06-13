import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/currency.dart';
import '../../../../core/widgets/error_view.dart';
import '../providers.dart';

/// Histórico: compras arquivadas (somente leitura).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archived = ref.watch(archivedListsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Histórico de compras')),
      body: archived.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorView(onRetry: () => ref.invalidate(archivedListsProvider)),
        data: (lists) => lists.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Nenhuma compra arquivada ainda.\n\nCompras concluídas '
                    'são arquivadas automaticamente após 24h.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: lists.length,
                itemBuilder: (context, i) {
                  final list = lists[i];
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(list.name),
                      subtitle: Text(
                        [
                          if (list.completedAt != null)
                            DateFormat('dd/MM/yyyy')
                                .format(list.completedAt!),
                          if (list.storeName != null) list.storeName!,
                          if (list.budget != null)
                            'Previsto: ${formatCurrency(list.budget!)}',
                        ].join(' • '),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/list/${list.id}'),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
