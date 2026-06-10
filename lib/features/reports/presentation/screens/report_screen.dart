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
          else ...[
            Text('Por categoria',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final e in byCategory) ...[
              _CategoryBar(
                spend: e,
                fraction: maxTotal > 0 ? e.total / maxTotal : 0,
                share: total > 0 ? e.total / total : 0,
              ),
              const SizedBox(height: 12),
            ],
          ],
          const _StoreSection(),
          const _TopProductsSection(),
          const _EvolutionSection(),
        ],
      ),
    );
  }
}

/// Gasto por mercado no mês (comparador).
class _StoreSection extends ConsumerWidget {
  const _StoreSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stores =
        ref.watch(spendByStoreProvider).value ?? const <StoreSpend>[];
    if (stores.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 32),
        Text('Por mercado', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        for (final s in stores)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.storefront_outlined),
            title: Text(s.store),
            trailing: Text(
              formatCurrency(s.total),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
      ],
    );
  }
}

/// Top produtos do mês por gasto.
class _TopProductsSection extends ConsumerWidget {
  const _TopProductsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top =
        ref.watch(topProductsProvider).value ?? const <ProductSpend>[];
    if (top.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 32),
        Text('Top produtos', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        for (final (i, p) in top.indexed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 12, child: Text('${i + 1}')),
            title: Text(p.name),
            trailing: Text(
              formatCurrency(p.total),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
      ],
    );
  }
}

/// Evolução do gasto nos últimos 6 meses.
class _EvolutionSection extends ConsumerWidget {
  const _EvolutionSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months =
        ref.watch(monthlyTotalsProvider).value ?? const <MonthlySpend>[];
    if (months.every((m) => m.total == 0)) return const SizedBox.shrink();

    final maxTotal =
        months.map((m) => m.total).reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 32),
        Text(
          'Evolução (6 meses)',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        for (final m in months) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DateFormat.MMM('pt_BR')
                    .format(DateTime(m.year, m.month))
                    .toUpperCase(),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(formatCurrency(m.total)),
            ],
          ),
          const SizedBox(height: 2),
          LinearProgressIndicator(
            value: maxTotal > 0 ? (m.total / maxTotal).clamp(0.0, 1.0) : 0,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 16),
      ],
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
