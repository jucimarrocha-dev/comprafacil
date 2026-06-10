import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/database/models.dart';
import '../../../../core/utils/currency.dart';
import '../../../budget/presentation/providers.dart';
import '../providers.dart';

class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (year, month) = ref.watch(selectedMonthProvider);
    final byCategory =
        ref.watch(spendByCategoryProvider).value ?? const <CategorySpend>[];
    final total = byCategory.fold<double>(0, (sum, e) => sum + e.total);
    final maxTotal =
        byCategory.isEmpty ? 0.0 : byCategory.first.total; // já vem ordenado
    final monthLabel = DateFormat.yMMMM('pt_BR').format(DateTime(year, month));

    return Scaffold(
      appBar: AppBar(title: const Text('Relatório do mês')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () =>
                    ref.read(selectedMonthProvider.notifier).previous(),
              ),
              Text(
                monthLabel[0].toUpperCase() + monthLabel.substring(1),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () =>
                    ref.read(selectedMonthProvider.notifier).next(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              title: const Text('Total gasto no mês'),
              trailing: Text(
                formatCurrency(total),
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (byCategory.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Sem compras concluídas neste mês.',
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final e in byCategory) ...[
              _CategoryBar(
                spend: e,
                fraction: maxTotal > 0 ? e.total / maxTotal : 0,
                share: total > 0 ? e.total / total : 0,
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.spend,
    required this.fraction,
    required this.share,
  });

  final CategorySpend spend;

  /// Proporção em relação à maior categoria (tamanho da barra).
  final double fraction;

  /// Participação no total do mês (percentual exibido).
  final double share;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${spend.icon} ${spend.name}'),
            Text(
              '${formatCurrency(spend.total)}  (${(share * 100).round()}%)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: fraction.clamp(0.0, 1.0),
          minHeight: 12,
          borderRadius: BorderRadius.circular(6),
        ),
      ],
    );
  }
}
