import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/currency.dart';
import '../../../../core/widgets/help_button.dart';
import '../../../shopping_list/presentation/widgets/budget_bar.dart';
import '../providers.dart';

class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (year, month) = ref.watch(selectedMonthProvider);
    final budget = ref.watch(monthlyBudgetProvider).value;
    final spent = ref.watch(monthlySpendProvider).value ?? 0;

    final limit = budget?.limitValue;
    final ratio = (limit != null && limit > 0) ? spent / limit : null;
    final monthLabel =
        DateFormat.yMMMM('pt_BR').format(DateTime(year, month));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Orçamento mensal'),
        actions: const [HelpButton(topic: 'budget')],
      ),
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
            child: Column(
              children: [
                ListTile(
                  title: const Text('Limite do mês'),
                  trailing: Text(
                    limit != null ? formatCurrency(limit) : 'Não definido',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  onTap: () => _editLimit(context, ref, year, month, limit),
                ),
                BudgetBar(spent: spent, budget: limit),
              ],
            ),
          ),
          if (ratio != null) ...[
            const SizedBox(height: 16),
            _AlertBanner(ratio: ratio, spent: spent, limit: limit!),
          ],
          const SizedBox(height: 16),
          Text(
            'O gasto do mês é a soma das compras concluídas '
            '(botão "Concluir compra" na lista).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Future<void> _editLimit(
    BuildContext context,
    WidgetRef ref,
    int year,
    int month,
    double? current,
  ) async {
    final controller = TextEditingController(
      text: current?.toStringAsFixed(2).replaceAll('.', ',') ?? '',
    );
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Limite do mês'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Valor',
            prefixText: r'R$ ',
            hintText: '1.200,00',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, parseCurrency(controller.text)),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (value != null && value > 0) {
      await ref.read(budgetRepositoryProvider).setLimit(year, month, value);
    }
  }
}

/// Alertas de 80% / 90% / 100% do limite.
/// TODO Sprint Android: disparar também notificação local.
class _AlertBanner extends StatelessWidget {
  const _AlertBanner({
    required this.ratio,
    required this.spent,
    required this.limit,
  });

  final double ratio;
  final double spent;
  final double limit;

  @override
  Widget build(BuildContext context) {
    final (String? message, Color color) = switch (ratio) {
      >= 1.0 => (
          '🚨 Limite atingido! ${formatCurrency(spent)} de '
              '${formatCurrency(limit)} (${(ratio * 100).round()}%)',
          Theme.of(context).colorScheme.error,
        ),
      >= 0.9 => (
          '⚠️ 90% do orçamento utilizado. Restam '
              '${formatCurrency(limit - spent)}.',
          Colors.deepOrange,
        ),
      >= 0.8 => (
          '⚠️ 80% do orçamento utilizado. Restam '
              '${formatCurrency(limit - spent)}.',
          Colors.orange,
        ),
      _ => (null, Colors.transparent),
    };

    if (message == null) return const SizedBox.shrink();

    return Card(
      color: color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          message,
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
