import 'dart:io';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/models.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/location/nearest_store.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/widgets/help_button.dart';
import '../../../auth/presentation/providers.dart';
import '../../../scanner/data/nfce_parse_service.dart';
import '../../../scanner/data/nfce_qrcode.dart';
import '../../../scanner/presentation/nfce_import_screen.dart';
import '../../../scanner/presentation/scanner_screen.dart';
import '../../../voice/presentation/voice_add_sheet.dart';
import '../providers.dart';
import '../widgets/add_item_sheet.dart';
import '../widgets/budget_bar.dart';
import '../widgets/conclude_dialog.dart';
import '../widgets/list_form_dialog.dart';
import '../widgets/price_dialog.dart';
import '../widgets/product_sheet.dart';

class ListDetailScreen extends ConsumerStatefulWidget {
  const ListDetailScreen({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<ListDetailScreen> createState() => _ListDetailScreenState();
}

class _ListDetailScreenState extends ConsumerState<ListDetailScreen> {
  late final _confetti =
      ConfettiController(duration: const Duration(seconds: 2));

  String get listId => widget.listId;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(listProvider(listId)).value;
    final itemsAsync = ref.watch(listItemsProvider(listId));
    final items = itemsAsync.value ?? const <ItemWithProduct>[];

    final spent = items
        .where((e) => e.item.isChecked)
        .fold<double>(0, (sum, e) => sum + e.lineTotal);
    final allChecked = items.isNotEmpty && items.every((e) => e.item.isChecked);

    // Somente leitura: concluída ou arquivada (trava imediata).
    // Correções: botão "Reabrir compra" (cadeado na AppBar).
    final isLocked = list != null &&
        (list.status == ListStatus.done ||
            list.status == ListStatus.archived);

    final estimated = ref.watch(estimatedTotalProvider(listId)).value;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        title: Text(list?.name ?? ''),
        actions: [
          const HelpButton(topic: 'list_detail'),
          if (isLocked && list.status == ListStatus.done)
            IconButton(
              tooltip: 'Reabrir compra (corrigir itens)',
              icon: const Icon(Icons.lock_open_outlined),
              onPressed: () async {
                await ref
                    .read(shoppingListRepositoryProvider)
                    .setStatus(listId, ListStatus.shopping);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Compra reaberta — conclua de novo ao terminar.',
                      ),
                    ),
                  );
                }
              },
            ),
          if (!isLocked) ...[
            IconButton(
              tooltip: 'Modo Mercado',
              icon: const Icon(Icons.storefront_outlined),
              onPressed: list == null
                  ? null
                  : () {
                      if (list.status == ListStatus.planning) {
                        ref
                            .read(shoppingListRepositoryProvider)
                            .setStatus(listId, ListStatus.shopping);
                      }
                      context.push('/list/$listId/shopping');
                    },
            ),
            IconButton(
              tooltip: 'Importar cupom fiscal',
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: list == null ? null : _importReceipt,
            ),
            IconButton(
              tooltip: 'Editar lista',
              icon: const Icon(Icons.edit_outlined),
              onPressed: list == null ? null : () => _editList(list),
            ),
          ],
          IconButton(
            tooltip: 'Compartilhar',
            icon: const Icon(Icons.share_outlined),
            onPressed: list == null ? null : () => _share(list, items, spent),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              BudgetBar(
                spent: spent,
                budget: list?.budget,
                estimated: estimated,
              ),
              if (isLocked)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.lock_outline, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'Compra finalizada — somente leitura',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              if (allChecked && !isLocked && list?.status != ListStatus.done)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FilledButton.tonalIcon(
                    onPressed: _conclude,
                    icon: const Icon(Icons.check),
                    label: const Text('Concluir compra'),
                  ),
                ),
              const Divider(height: 16),
              Expanded(
                child: items.isEmpty
                    ? const Center(child: Text('Lista vazia. Adicione itens!'))
                    : _GroupedItems(
                        items: items,
                        listId: listId,
                        readOnly: isLocked,
                      ),
              ),
            ],
          ),
          // 🎉 Celebração ao concluir a compra
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              numberOfParticles: 35,
              emissionFrequency: 0.05,
              gravity: 0.25,
              shouldLoop: false,
              colors: const [
                Colors.green,
                Colors.orange,
                Colors.blue,
                Colors.pink,
                Colors.yellow,
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: isLocked
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (Platform.isAndroid || Platform.isIOS)
                  FloatingActionButton.small(
                    heroTag: 'voice',
                    tooltip: 'Adicionar por voz',
                    onPressed: () => showVoiceAddSheet(context, listId),
                    child: const Icon(Icons.mic),
                  ),
                const SizedBox(height: 12),
                FloatingActionButton(
                  heroTag: 'add',
                  onPressed: () => showAddItemSheet(context, listId),
                  child: const Icon(Icons.add),
                ),
              ],
            ),
    );
  }

  Future<void> _conclude() async {
    final repo = ref.read(shoppingListRepositoryProvider);
    final stores = await repo.recentStores();
    if (!mounted) return;

    // Best-effort: dispara agora, mas não espera — o diálogo abre na
    // hora e os chips de "perto de você" aparecem quando (e se) a posição
    // chegar.
    final positionFuture = LocationService.currentPosition();
    final nearbyStoresFuture = positionFuture.then((pos) async {
      if (pos == null) return const <String>[];
      final known = await repo.allStores();
      return [
        for (final s in nearbyStores(lat: pos.lat, lng: pos.lng, knownStores: known))
          s.name,
      ];
    });

    final result = await showConcludeDialog(
      context,
      stores,
      nearbyStoresFuture: nearbyStoresFuture,
    );
    if (result == null) return;
    final position = await positionFuture;
    await repo.completeList(
      listId,
      storeName: result.$2.isEmpty ? null : result.$2,
      lat: position?.lat,
      lng: position?.lng,
    );
    HapticFeedback.mediumImpact();
    _confetti.play();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 Compra concluída! Preços salvos no histórico.'),
        ),
      );
    }
  }

  Future<void> _importReceipt() async {
    final scanned =
        await Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
    if (scanned == null || !mounted) return;

    final qr = parseNfceQrCode(scanned);
    if (qr == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Isso não parece um QR de cupom fiscal (NFC-e).',
          ),
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final client = ref.read(supabaseClientProvider);
      final receipt = await NfceParseService.parse(client, qr.url);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop(); // fecha o indicador de carregamento
      await Navigator.of(context, rootNavigator: true).push<bool>(
        MaterialPageRoute(
          builder: (_) => NfceImportScreen(listId: listId, receipt: receipt),
        ),
      );
    } on NfceParseException catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e, st) {
      // Erro inesperado (não NfceParseException) -- manda pro Sentry em
      // vez de só engolir: foi falta disto que tornou o bug do router
      // (appRouterProvider recriando a pilha) tão difícil de rastrear.
      await Sentry.captureException(e, stackTrace: st);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não consegui consultar o cupom. Tente de novo.'),
        ),
      );
    }
  }

  Future<void> _editList(ShoppingList list) async {
    final result = await showListFormDialog(
      context,
      initialName: list.name,
      initialBudget: list.budget,
    );
    if (result == null) return;
    await ref.read(shoppingListRepositoryProvider).updateListInfo(
          list.id,
          name: result.name,
          budget: result.budget,
        );
  }

  void _share(ShoppingList list, List<ItemWithProduct> items, double spent) {
    final buffer = StringBuffer('🛒 ${list.name}\n\n');
    for (final e in items) {
      final check = e.item.isChecked ? '✅' : '⬜';
      final qty = e.item.quantity == 1
          ? ''
          : ' x${e.item.quantity.toStringAsFixed(e.item.quantity % 1 == 0 ? 0 : 2)}';
      buffer.writeln('$check ${e.product.name}$qty');
    }
    if (list.budget != null) {
      buffer.writeln('\nPrevisto: ${formatCurrency(list.budget!)}');
    }
    if (spent > 0) buffer.writeln('Já gasto: ${formatCurrency(spent)}');
    SharePlus.instance.share(ShareParams(text: buffer.toString()));
  }
}

/// Itens agrupados por categoria, na ordem do corredor (aisleOrder).
class _GroupedItems extends ConsumerWidget {
  const _GroupedItems({
    required this.items,
    required this.listId,
    this.readOnly = false,
  });

  final List<ItemWithProduct> items;
  final String listId;
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final widgets = <Widget>[];
    String? lastCategoryId;

    for (final e in items) {
      if (e.category?.id != lastCategoryId) {
        lastCategoryId = e.category?.id;
        widgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              '${e.category?.icon ?? '🛒'} ${e.category?.name ?? 'Outros'}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
            ),
          ),
        );
      }
      widgets.add(_ItemTile(entry: e, readOnly: readOnly));
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: widgets,
    );
  }
}

class _ItemTile extends ConsumerWidget {
  const _ItemTile({required this.entry, this.readOnly = false});

  final ItemWithProduct entry;
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(shoppingListRepositoryProvider);
    final item = entry.item;

    final subtitleParts = <String>[
      if (item.quantity != 1)
        'Qtd: ${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2)}',
      if (item.unitPrice != null && item.unitPrice! > 0)
        formatCurrency(item.unitPrice!) +
            (item.quantity != 1 ? ' • ${formatCurrency(entry.lineTotal)}' : ''),
      if (item.note != null && item.note!.isNotEmpty) item.note!,
    ];

    return Dismissible(
      key: ValueKey(item.id),
      direction:
          readOnly ? DismissDirection.none : DismissDirection.endToStart,
      background: Container(
        color: Theme.of(context).colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) {
        repo.removeItem(item.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${entry.product.name} removido'),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Desfazer',
              onPressed: () => repo.restoreItem(item.id),
            ),
          ),
        );
      },
      child: CheckboxListTile(
        value: item.isChecked,
        controlAffinity: ListTileControlAffinity.leading,
        secondary: InkWell(
          onTap: () =>
              showProductSheet(context, entry.product, readOnly: readOnly),
          borderRadius: BorderRadius.circular(20),
          child: entry.product.photoPath != null &&
                  File(entry.product.photoPath!).existsSync()
              ? CircleAvatar(
                  backgroundImage: FileImage(File(entry.product.photoPath!)),
                )
              : const CircleAvatar(
                  child: Icon(Icons.edit_outlined, size: 18)),
        ),
        title: Text(
          entry.product.name,
          style: item.isChecked
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null,
        ),
        subtitle:
            subtitleParts.isEmpty ? null : Text(subtitleParts.join(' • ')),
        onChanged: readOnly
            ? null
            : (checked) async {
                if (checked == null) return;
                if (!checked) {
                  await repo.toggleItem(item.id, checked: false);
                  return;
                }
                // Pré-preenche com o preço já informado ou o último pago.
                final initialPrice = item.unitPrice ??
                    await ref
                        .read(productRepositoryProvider)
                        .lastPrice(entry.product.id);
                if (!context.mounted) return;
                final result = await showPriceDialog(
                  context,
                  productName: entry.product.name,
                  initialPrice: initialPrice,
                  initialQuantity: item.quantity,
                );
                if (result == null) return; // cancelou — não marca
                HapticFeedback.lightImpact();
                await repo.toggleItem(
                  item.id,
                  checked: true,
                  unitPrice: result.price > 0 ? result.price : null,
                  quantity: result.quantity,
                );
              },
      ),
    );
  }
}
