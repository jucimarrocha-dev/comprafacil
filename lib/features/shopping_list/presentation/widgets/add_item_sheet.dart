import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/database/app_database.dart';
import '../../../scanner/data/open_food_facts_service.dart';
import '../../../scanner/presentation/scanner_screen.dart';
import '../../domain/shopping_list_repository.dart';
import '../providers.dart';

/// Bottom sheet para adicionar item, com autocomplete por histórico.
Future<void> showAddItemSheet(BuildContext context, String listId) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: AddItemSheet(listId: listId),
    ),
  );
}

class AddItemSheet extends ConsumerStatefulWidget {
  const AddItemSheet({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends ConsumerState<AddItemSheet> {
  final _qtyController = TextEditingController(text: '1');
  final _noteController = TextEditingController();

  String _name = '';
  Product? _selectedProduct;
  String? _categoryId;
  bool _saving = false;
  bool _scanning = false;
  String? _scannedBarcode;
  String? _scannedBrand;
  double? _scannedPackageQuantity;
  String? _scannedPackageUnit;
  String? _scannedImageUrl;
  String? _infoMessage; // feedback exibido dentro do sheet
  TextEditingController? _nameFieldController;

  bool get _scannerAvailable =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void dispose() {
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).value ?? const [];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Adicionar item',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Autocomplete<Product>(
            displayStringForOption: (p) => p.name,
            optionsBuilder: (value) async {
              _name = value.text;
              _selectedProduct = null;
              if (value.text.length < 2) return const Iterable.empty();
              return ref
                  .read(productRepositoryProvider)
                  .search(value.text);
            },
            onSelected: (p) => setState(() {
              _selectedProduct = p;
              _name = p.name;
              _categoryId = p.categoryId; // pré-preenche a categoria
              _infoMessage = null;
            }),
            fieldViewBuilder:
                (context, controller, focusNode, onFieldSubmitted) {
              _nameFieldController = controller;
              return TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Produto',
                  hintText: 'Ex.: Arroz 5kg',
                  suffixIcon: _scannerAvailable
                      ? IconButton(
                          tooltip: 'Escanear código de barras',
                          icon: _scanning
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : const Icon(Icons.qr_code_scanner),
                          onPressed: _scanning ? null : _scanBarcode,
                        )
                      : null,
                ),
                onChanged: (v) => _name = v,
                onSubmitted: (_) => onFieldSubmitted(),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _qtyController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Qtd.'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  // NÃO migrar para `initialValue` apesar do aviso de
                  // deprecação: _categoryId muda por fora do dropdown
                  // (autocomplete, categoria nova, código de barras) e o
                  // FormFieldState não relê initialValue no didUpdateWidget
                  // — a categoria pré-preenchida pararia de aparecer.
                  // ignore: deprecated_member_use
                  value: _categoryId,
                  decoration: const InputDecoration(labelText: 'Categoria'),
                  // Lista longa: altura limitada com rolagem interna,
                  // flutuando sobre a tela; cantos discretos.
                  menuMaxHeight: 320,
                  borderRadius: BorderRadius.circular(10),
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Automática'),
                    ),
                    for (final c in categories)
                      DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(
                          '${c.icon} ${c.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
              ),
              IconButton(
                tooltip: 'Cadastrar nova categoria',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () async {
                  final created = await _createCategory();
                  // Seleciona apenas se realmente cadastrou.
                  if (created != null) {
                    setState(() => _categoryId = created.id);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteController,
            decoration: const InputDecoration(
              labelText: 'Observação (opcional)',
              hintText: 'Ex.: marca X, se tiver promoção',
            ),
          ),
          if (_infoMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .secondaryContainer
                    .withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_infoMessage!)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar'),
          ),
        ],
      ),
    );
  }

  /// Cria categoria personalizada via dialog (nome + emoji).
  Future<Category?> _createCategory() async {
    final nameController = TextEditingController();
    final iconController = TextEditingController(text: '🏷️');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nova categoria'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nome',
                hintText: 'Ex.: Churrasco',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: iconController,
              decoration: const InputDecoration(
                labelText: 'Emoji (opcional)',
              ),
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
      ),
    );
    final name = nameController.text.trim();
    if (ok != true || name.isEmpty) return null;
    final icon = iconController.text.trim();
    return ref.read(productRepositoryProvider).createCategory(
          name: name,
          icon: icon.isEmpty ? '🏷️' : icon,
        );
  }

  /// Escaneia o código: produto conhecido → seleciona direto;
  /// desconhecido → busca nome/marca no Open Food Facts.
  Future<void> _scanBarcode() async {
    // rootNavigator: garante que a câmera abre ACIMA do bottom sheet.
    final barcode =
        await Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
    if (barcode == null || !mounted) return;

    setState(() {
      _scanning = true;
      _infoMessage = null;
    });
    try {
      // 1. Produto já conhecido (comprado antes)?
      final known =
          await ref.read(productRepositoryProvider).byBarcode(barcode);
      if (known != null) {
        setState(() {
          _selectedProduct = known;
          _name = known.name;
          _categoryId = known.categoryId;
          _nameFieldController?.text = known.name;
        });
        return;
      }

      // 2. Base aberta Open Food Facts.
      _scannedBarcode = barcode;
      final info = await OpenFoodFactsService.fetch(barcode);
      if (info != null && mounted) {
        // Nenhuma categoria existente bateu, mas a OFF trouxe uma tag --
        // cadastra automaticamente em vez de deixar sem categoria (usuário
        // sempre pode trocar depois no dropdown).
        var categoryId = info.categoryId;
        if (categoryId == null && info.suggestedCategoryName != null) {
          final category = await ref
              .read(productRepositoryProvider)
              .findOrCreateCategoryByName(name: info.suggestedCategoryName!);
          categoryId = category.id;
        }
        if (!mounted) return;
        setState(() {
          _selectedProduct = null;
          _name = info.name;
          _scannedBrand = info.brand;
          _categoryId = categoryId;
          _scannedPackageQuantity = info.packageQuantity;
          _scannedPackageUnit = info.packageUnit;
          _scannedImageUrl = info.imageUrl;
          _nameFieldController?.text = info.name;
        });
      } else if (mounted) {
        setState(() {
          _infoMessage = 'Produto não encontrado na base. Digite o nome — '
              'o código fica salvo para a próxima leitura.';
        });
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _save() async {
    final name = _name.trim();
    if (name.isEmpty) return;

    // Aviso de duplicado: o item já está nesta lista?
    final current =
        ref.read(listItemsProvider(widget.listId)).value ?? const [];
    final duplicate = current.where((e) {
      if (e.item.isChecked) return false;
      if (_selectedProduct != null) {
        return e.product.id == _selectedProduct!.id;
      }
      return e.product.name.toLowerCase() == name.toLowerCase();
    }).firstOrNull;
    if (duplicate != null && mounted) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Item já está na lista'),
          content: Text(
            '"${duplicate.product.name}" já foi adicionado '
            '(Qtd: ${duplicate.item.quantity.toStringAsFixed(duplicate.item.quantity % 1 == 0 ? 0 : 2)}). '
            'Adicionar mesmo assim?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Adicionar mesmo assim'),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    setState(() => _saving = true);
    final qty =
        double.tryParse(_qtyController.text.replaceAll(',', '.')) ?? 1;
    await ref.read(shoppingListRepositoryProvider).addItem(
          listId: widget.listId,
          productName: name,
          productId: _selectedProduct?.id,
          categoryId: _categoryId,
          quantity: qty,
          note: _noteController.text.trim().isEmpty
              ? null
              : _noteController.text.trim(),
          barcode: _scannedBarcode,
          brand: _scannedBrand,
          packageQuantity: _scannedPackageQuantity,
          packageUnit: _scannedPackageUnit,
        );

    // Não espera a foto: o item já está salvo, a foto é um complemento
    // que chega depois (ou nunca, se a rede falhar — sem problema). Lê o
    // repositório AGORA, com o widget ainda montado — o resto do trabalho
    // roda depois do pop, quando `ref` já não é mais seguro de usar.
    if (_scannedImageUrl != null && _scannedBarcode != null) {
      final repo = ref.read(productRepositoryProvider);
      unawaited(_attachOffPhoto(repo, _scannedImageUrl!, _scannedBarcode!));
    }

    if (mounted) Navigator.pop(context);
  }

  /// Baixa a foto da Open Food Facts e grava no produto — só se ele ainda
  /// não tiver foto (nunca substitui uma foto que o usuário já escolheu).
  static Future<void> _attachOffPhoto(
    ProductRepository repo,
    String imageUrl,
    String barcode,
  ) async {
    final product = await repo.byBarcode(barcode);
    if (product == null || product.photoPath != null) return;

    final bytes = await OpenFoodFactsService.downloadImage(imageUrl);
    if (bytes == null) return;

    final docs = await getApplicationDocumentsDirectory();
    final photosDir = Directory('${docs.path}/product_photos');
    if (!photosDir.existsSync()) photosDir.createSync(recursive: true);
    final dest = '${photosDir.path}/${product.id}.jpg';
    await File(dest).writeAsBytes(bytes);

    await repo.updateProduct(product.id, photoPath: dest);
  }
}
