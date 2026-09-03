import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/models.dart';
import '../../../core/utils/currency.dart';
import '../../../core/utils/unit_price.dart';
import '../../../core/widgets/help_button.dart';
import '../../auth/presentation/providers.dart';
import '../../shopping_list/presentation/providers.dart';

/// Comparador de preços: onde o produto está mais barato.
class PricesScreen extends ConsumerStatefulWidget {
  const PricesScreen({super.key});

  @override
  ConsumerState<PricesScreen> createState() => _PricesScreenState();
}

class _PricesScreenState extends ConsumerState<PricesScreen> {
  Product? _product;
  List<StorePriceStats>? _familyStats;
  List<StorePriceStats>? _communityStats;
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comparador de preços'),
        actions: const [HelpButton(topic: 'prices')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Autocomplete<Product>(
            displayStringForOption: (p) => p.name,
            optionsBuilder: (value) async {
              if (value.text.length < 2) return const Iterable.empty();
              return ref.read(productRepositoryProvider).search(value.text);
            },
            onSelected: _select,
            fieldViewBuilder:
                (context, controller, focusNode, onFieldSubmitted) =>
                    TextField(
              controller: controller,
              focusNode: focusNode,
              decoration: const InputDecoration(
                labelText: 'Qual produto?',
                hintText: 'Ex.: Café',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (_) => onFieldSubmitted(),
            ),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_product == null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Busque um produto para ver onde ele está mais barato — '
                'nos seus mercados e na comunidade do CompraFacil.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          else ...[
            Text(
              _product!.name,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            _StatsCard(
              title: '🏠 Nas suas compras',
              stats: _familyStats ?? const [],
              product: _product!,
              emptyMessage: 'Você ainda não registrou preços deste produto. '
                  'Informe o mercado ao concluir as compras.',
            ),
            const SizedBox(height: 12),
            _StatsCard(
              title: '🌎 Comunidade (90 dias)',
              stats: _communityStats ?? const [],
              product: _product!,
              emptyMessage: _product!.barcode == null
                  ? 'Produto sem código de barras — escaneie o código ao '
                      'adicionar para participar dos preços comunitários.'
                  : 'Sem registros da comunidade ainda. Os preços que sua '
                      'família registra (com código de barras + mercado) '
                      'ajudam todo mundo!',
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _select(Product product) async {
    setState(() {
      _product = product;
      _loading = true;
      _familyStats = null;
      _communityStats = null;
    });

    final family = await ref
        .read(productRepositoryProvider)
        .storePriceStats(product.id);

    List<StorePriceStats> community = const [];
    final barcode = product.barcode;
    final session = ref.read(sessionProvider);
    if (barcode != null && barcode.isNotEmpty && session != null) {
      community = await _fetchCommunity(barcode);
    }

    if (mounted) {
      setState(() {
        _familyStats = family;
        _communityStats = community;
        _loading = false;
      });
    }
  }

  Future<List<StorePriceStats>> _fetchCommunity(String barcode) async {
    try {
      final since = DateTime.now()
          .subtract(const Duration(days: 90))
          .toUtc()
          .toIso8601String();
      final rows = await ref
          .read(supabaseClientProvider)
          .from('community_prices')
          .select('store_name, price, created_at')
          .eq('barcode', barcode)
          .gte('created_at', since)
          .order('created_at', ascending: false)
          .limit(300);

      final byStore = <String, List<({double price, DateTime date})>>{};
      for (final r in rows) {
        final store = r['store_name'] as String;
        byStore.putIfAbsent(store, () => []).add((
          price: (r['price'] as num).toDouble(),
          date: DateTime.parse(r['created_at'] as String).toLocal(),
        ));
      }
      final stats = [
        for (final e in byStore.entries)
          StorePriceStats(
            store: e.key,
            lowestPrice:
                e.value.map((v) => v.price).reduce((a, b) => a < b ? a : b),
            latestPrice: e.value.first.price,
            latestDate: e.value.first.date,
            samples: e.value.length,
          ),
      ]..sort((a, b) => a.lowestPrice.compareTo(b.lowestPrice));
      return stats;
    } catch (_) {
      return const [];
    }
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.title,
    required this.stats,
    required this.product,
    required this.emptyMessage,
  });

  final String title;
  final List<StorePriceStats> stats;
  final Product product;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yy');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (stats.isEmpty)
              Text(
                emptyMessage,
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              for (final (i, s) in stats.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      if (i == 0)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child:
                              Icon(Icons.star, size: 18, color: Colors.green),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.store,
                              style: TextStyle(
                                fontWeight: i == 0
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            Text(
                              'último: ${formatCurrency(s.latestPrice)} em '
                              '${dateFormat.format(s.latestDate)} • '
                              '${s.samples} registro${s.samples > 1 ? 's' : ''}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatCurrency(s.lowestPrice),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: i == 0 ? Colors.green : null,
                            ),
                          ),
                          if (unitPriceLabel(
                                price: s.lowestPrice,
                                packageQuantity: product.packageQuantity,
                                packageUnit: product.packageUnit,
                              )
                              case final label?)
                            Text(
                              label,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
