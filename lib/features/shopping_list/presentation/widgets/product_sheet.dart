import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/database/app_database.dart';
import '../providers.dart';

/// Ficha do produto: foto, marca e observações.
Future<void> showProductSheet(BuildContext context, Product product) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ProductSheet(product: product),
    ),
  );
}

class ProductSheet extends ConsumerStatefulWidget {
  const ProductSheet({super.key, required this.product});

  final Product product;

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
    return Padding(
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
          const SizedBox(height: 16),
          Center(
            child: InkWell(
              onTap: _pickPhoto,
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
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined, size: 36),
                          SizedBox(height: 8),
                          Text('Adicionar foto'),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _brandController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Marca favorita',
              hintText: 'Ex.: Melitta',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesController,
            decoration: const InputDecoration(
              labelText: 'Observações',
              hintText: 'Ex.: preferir embalagem de 500g',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Salvar'),
          ),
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
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 80, // compressão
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
