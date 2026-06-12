import 'package:flutter/material.dart';

import '../../../../core/utils/currency.dart';

/// Barra de progresso: gasto vs. valor previsto.
class BudgetBar extends StatelessWidget {
  const BudgetBar({super.key, required this.spent, this.budget, this.estimated});

  final double spent;
  final double? budget;

  /// Custo estimado da lista inteira (últimos preços conhecidos).
  final double? estimated;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasBudget = budget != null && budget! > 0;
    final ratio = hasBudget ? (spent / budget!).clamp(0.0, 1.0) : null;
    final over = hasBudget && spent > budget!;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Já gasto', style: Theme.of(context).textTheme.labelLarge),
              Text(
                hasBudget
                    ? '${formatCurrency(spent)} / ${formatCurrency(budget!)}'
                    : formatCurrency(spent),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: over ? scheme.error : null,
                    ),
              ),
            ],
          ),
          if (estimated != null && estimated! > spent) ...[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Estimado: ${formatCurrency(estimated!)} '
                '(pelos últimos preços)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
          if (ratio != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: ratio,
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: over
                  ? scheme.error
                  : ratio > 0.8
                      ? Colors.orange
                      : scheme.primary,
            ),
            if (over) ...[
              const SizedBox(height: 4),
              Text(
                'Orçamento estourado em ${formatCurrency(spent - budget!)}',
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
