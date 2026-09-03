import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/models.dart';
import '../../../../core/widgets/help_button.dart';
import '../../../shopping_list/presentation/providers.dart';
import '../providers.dart';

/// Aviso de que o sistema está bloqueando as notificações do app.
///
/// Sem ele o lembrete é criado, aparece na lista e a hora passa em branco,
/// sem nenhuma pista do motivo — foi assim que um lembrete real deixou de
/// tocar sem ninguém entender por quê.
class _AvisoNotificacoesBloqueadas extends ConsumerStatefulWidget {
  const _AvisoNotificacoesBloqueadas();

  @override
  ConsumerState<_AvisoNotificacoesBloqueadas> createState() =>
      _AvisoNotificacoesBloqueadasState();
}

class _AvisoNotificacoesBloqueadasState
    extends ConsumerState<_AvisoNotificacoesBloqueadas> {
  bool _pedindo = false;

  Future<void> _pedirPermissao() async {
    setState(() => _pedindo = true);
    final permitido = await ref
        .read(notificationServiceProvider)
        .requestNotificationsPermission();
    if (!mounted) return;
    setState(() => _pedindo = false);

    if (permitido) {
      ref.invalidate(notificationsAllowedProvider);
      return;
    }
    // Negada em definitivo: o Android não exibe mais o diálogo, só resta
    // o caminho manual.
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ative nas Configurações'),
        content: const Text(
          'O Android não pergunta de novo depois que a permissão é '
          'negada.\n\n'
          'Vá em Configurações → Apps → Lista Fácil → Notificações e '
          'ative. Depois volte aqui.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_off_outlined,
                    color: scheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Seus lembretes não vão tocar',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'As notificações deste app estão desativadas no sistema. '
              'Os lembretes continuam salvos, mas nenhum aviso aparece na '
              'hora marcada.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: _pedindo ? null : _pedirPermissao,
                child: Text(_pedindo ? 'Aguarde…' : 'Ativar notificações'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final smart = ref.watch(smartRemindersProvider);
    final suggestions =
        ref.watch(suggestionsProvider).value ?? const <PurchaseSuggestion>[];
    final reminders = ref.watch(remindersProvider).value ?? const <Reminder>[];

    // `false` só quando a checagem já respondeu: enquanto carrega não
    // mostramos nada, para o aviso não piscar na abertura da tela.
    final notificacoesBloqueadas =
        ref.watch(notificationsAllowedProvider).value == false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lembretes'),
        actions: const [HelpButton(topic: 'reminders')],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          if (notificacoesBloqueadas) const _AvisoNotificacoesBloqueadas(),
          SwitchListTile(
            title: const Text('Lembretes inteligentes'),
            subtitle: const Text(
              'Sugere produtos com base na sua frequência de compra '
              '(máx. 1 notificação por dia)',
            ),
            value: smart,
            onChanged: (v) =>
                ref.read(smartRemindersProvider.notifier).set(v),
          ),
          if (smart && suggestions.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                'Está na hora de comprar',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
            ),
            for (final s in suggestions) _SuggestionTile(suggestion: s),
          ],
          const Divider(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Meus lembretes',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          if (reminders.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Nenhum lembrete. Toque em + para criar — o app te '
                'notifica na data marcada.',
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final r in reminders) _ReminderTile(reminder: r),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addReminder(context, ref),
        child: const Icon(Icons.add_alert_outlined),
      ),
    );
  }

  Future<void> _addReminder(BuildContext context, WidgetRef ref) async {
    final titleController = TextEditingController();
    DateTime date = DateTime.now().add(const Duration(days: 1));
    TimeOfDay time = const TimeOfDay(hour: 9, minute: 0);
    int? repeatDays;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final dateLabel = DateFormat('dd/MM/yy').format(date);
          final timeLabel = time.format(context);
          return AlertDialog(
            title: const Text('Novo lembrete'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'O que comprar?',
                    hintText: 'Ex.: Ração do cachorro',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(dateLabel),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: date,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now()
                                .add(const Duration(days: 365)),
                          );
                          if (picked != null) setState(() => date = picked);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.schedule, size: 16),
                        label: Text(timeLabel),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: time,
                          );
                          if (picked != null) setState(() => time = picked);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  initialValue: repeatDays,
                  decoration: const InputDecoration(labelText: 'Repetir'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Uma vez')),
                    DropdownMenuItem(value: 7, child: Text('Toda semana')),
                    DropdownMenuItem(
                        value: 14, child: Text('A cada 2 semanas')),
                    DropdownMenuItem(value: 30, child: Text('Todo mês')),
                  ],
                  onChanged: (v) => setState(() => repeatDays = v),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Criar'),
              ),
            ],
          );
        },
      ),
    );

    if (saved != true || titleController.text.trim().isEmpty) return;
    await ref.read(reminderRepositoryProvider).addReminder(
          title: titleController.text.trim(),
          firstDate: DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          ),
          repeatDays: repeatDays,
        );
    ref.invalidate(reminderSchedulerProvider);
  }
}

class _SuggestionTile extends ConsumerWidget {
  const _SuggestionTile({required this.suggestion});

  final PurchaseSuggestion suggestion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: const Icon(Icons.lightbulb_outline),
      title: Text(suggestion.name),
      subtitle: Text(
        'Você compra a cada ~${suggestion.avgDays.round()} dias • '
        'última há ${suggestion.daysSince} dias',
      ),
      trailing: IconButton(
        tooltip: 'Adicionar à próxima compra',
        icon: const Icon(Icons.add_shopping_cart),
        color: Theme.of(context).colorScheme.primary,
        onPressed: () async {
          final listRepo = ref.read(shoppingListRepositoryProvider);
          final lists = await listRepo.watchLists().first;
          final target =
              lists.where((l) => l.status == ListStatus.planning).firstOrNull;
          final listId =
              target?.id ?? await listRepo.createList(name: 'Próxima compra');
          await listRepo.addItem(
            listId: listId,
            productName: suggestion.name,
            productId: suggestion.productId,
            quantity: 1,
          );
          ref.invalidate(suggestionsProvider);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${suggestion.name} adicionado a '
                  '"${target?.name ?? 'Próxima compra'}"',
                ),
              ),
            );
          }
        },
      ),
    );
  }
}

class _ReminderTile extends ConsumerWidget {
  const _ReminderTile({required this.reminder});

  final Reminder reminder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(reminderRepositoryProvider);
    final dateLabel =
        DateFormat('dd/MM/yyyy HH:mm').format(reminder.nextDate);
    final repeatLabel = switch (reminder.repeatDays) {
      null => 'uma vez',
      7 => 'toda semana',
      14 => 'a cada 2 semanas',
      30 => 'todo mês',
      final d => 'a cada $d dias',
    };

    return ListTile(
      leading: const Icon(Icons.notifications_outlined),
      title: Text(reminder.title),
      subtitle: Text('$dateLabel • $repeatLabel'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch(
            value: reminder.enabled,
            onChanged: (v) async {
              await repo.setEnabled(reminder.id, v);
              ref.invalidate(reminderSchedulerProvider);
            },
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await repo.deleteReminder(reminder.id);
              ref.invalidate(reminderSchedulerProvider);
            },
          ),
        ],
      ),
    );
  }
}
