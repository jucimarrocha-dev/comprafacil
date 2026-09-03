import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'package:intl/intl.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/utils/unit_price.dart';
import '../providers.dart';

/// Ficha do produto: foto, marca e observações.
/// [readOnly] = só visualizar (listas finalizadas/arquivadas).
Future<void> showProductSheet(
  BuildContext context,
  Product product, {
  bool readOnly = false,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ProductSheet(product: product, readOnly: readOnly),
    ),
  );
}

class ProductSheet extends ConsumerStatefulWidget {
  const ProductSheet({
    super.key,
    required this.product,
    this.readOnly = false,
  });

  final Product product;
  final bool readOnly;

  @override
  ConsumerState<ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends ConsumerState<ProductSheet> {
  late final _brandController =
      TextEditingController(text: widget.product.brand);
  late final _notesController =
      TextEditingController(text: widget.product.notes);

  String? _photoPath;

  @override
  void initState() {
    super.initState();
    _photoPath = widget.product.photoPath;
  }

  @override
  void dispose() {
    _brandController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.product.name,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          if (widget.product.packageQuantity != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Embalagem: ${packageSizeLabel(
                  widget.product.packageQuantity!,
                  widget.product.packageUnit,
                )}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 16),
          Center(
            child: InkWell(
              onTap: widget.readOnly ? null : _pickPhoto,
              borderRadius: BorderRadius.circular(12),
              child: _photoPath != null && File(_photoPath!).existsSync()
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_photoPath!),
                        width: 140,
                        height: 140,
                        fit: BoxFit.cover,
                      ),
                    )
                  : Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            widget.readOnly
                                ? Icons.image_not_supported_outlined
                                : Icons.add_a_photo_outlined,
                            size: 36,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.readOnly ? 'Sem foto' : 'Adicionar foto',
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _brandController,
            enabled: !widget.readOnly,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Marca favorita',
              hintText: 'Ex.: Melitta',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesController,
            enabled: !widget.readOnly,
            decoration: const InputDecoration(
              labelText: 'Observações',
              hintText: 'Ex.: preferir embalagem de 500g',
            ),
          ),
          const SizedBox(height: 16),
          if (!widget.readOnly)
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Salvar'),
            ),
          const SizedBox(height: 8),
          _PriceHistory(product: widget.product),
        ],
      ),
    );
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tirar foto'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Escolher da galeria'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      // Fotos exibidas no máx. a 140px — 512px/70 já sobra qualidade
      // e ocupa ~5x menos espaço (local e no Storage).
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 70,
      );
      if (picked == null) return;

      // Copia para o diretório do app (a origem pode ser temporária).
      final docs = await getApplicationDocumentsDirectory();
      final photosDir = Directory('${docs.path}/product_photos');
      if (!photosDir.existsSync()) photosDir.createSync(recursive: true);
      final dest = '${photosDir.path}/${widget.product.id}.jpg';
      await File(picked.path).copy(dest);

      // Limpa o cache de imagem para refletir a troca do arquivo.
      imageCache.clear();
      imageCache.clearLiveImages();
      setState(() => _photoPath = dest);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível obter a foto: $e')),
        );
      }
    }
  }

  Future<void> _save() async {
    await ref.read(productRepositoryProvider).updateProduct(
          widget.product.id,
          brand: _brandController.text.trim().isEmpty
              ? null
              : _brandController.text.trim(),
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          photoPath: _photoPath,
        );
    if (mounted) Navigator.pop(context);
  }
}

/// Histórico de preços do produto, com o menor preço destacado.
class _PriceHistory extends ConsumerWidget {
  const _PriceHistory({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<PriceRecord>>(
      future: ref.read(productRepositoryProvider).priceHistory(product.id),
      builder: (context, snapshot) {
        final records = snapshot.data ?? const <PriceRecord>[];
        if (records.isEmpty) return const SizedBox.shrink();

        final minPrice =
            records.map((r) => r.price).reduce((a, b) => a < b ? a : b);
        final dateFormat = DateFormat('dd/MM/yy');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 24),
            Text(
              'Histórico de preços',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            for (final r in records)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${dateFormat.format(r.date)}'
                        '${r.storeName != null ? '  •  ${r.storeName}' : ''}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatCurrency(r.price),
                          style: TextStyle(
                            fontWeight: r.price == minPrice
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: r.price == minPrice ? Colors.green : null,
                          ),
                        ),
                        if (unitPriceLabel(
                              price: r.price,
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
                    if (r.price == minPrice) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.star, size: 14, color: Colors.green),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
