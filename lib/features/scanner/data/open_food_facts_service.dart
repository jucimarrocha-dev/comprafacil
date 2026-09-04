import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'off_category_mapper.dart';
import 'off_quantity_parser.dart';

/// Consulta a base aberta Open Food Facts pelo código de barras.
/// Retorna null se o produto não for encontrado (usuário digita o nome).
abstract final class OpenFoodFactsService {
  static Future<
      ({
        String name,
        String? brand,
        String? categoryId,
        // Preenchido só quando categoryId é null e a OFF trouxe alguma tag
        // -- deixa o chamador decidir se cadastra a categoria automática
        // (precisa do banco, que este service não acessa).
        String? suggestedCategoryName,
        double? packageQuantity,
        String? packageUnit,
        String? imageUrl,
      })?> fetch(String barcode) async {
    try {
      final uri = Uri.parse(
        'https://world.openfoodfacts.org/api/v2/product/$barcode.json'
        '?fields=product_name,product_name_pt,brands,categories_tags_pt,'
        'quantity,image_url',
      );
      final response = await http.get(
        uri,
        headers: {'User-Agent': 'CompraFacil/1.0 (app familiar)'},
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final product = json['product'] as Map<String, dynamic>?;
      if (product == null) return null;

      final name = ((product['product_name_pt'] as String?)?.trim().isNotEmpty ??
              false)
          ? (product['product_name_pt'] as String).trim()
          : (product['product_name'] as String?)?.trim();
      if (name == null || name.isEmpty) return null;

      final brand =
          (product['brands'] as String?)?.split(',').first.trim();
      final categoryTags = (product['categories_tags_pt'] as List<dynamic>?)
              ?.cast<String>() ??
          const [];
      final package = parsePackageQuantity(product['quantity'] as String?);
      final imageUrl = product['image_url'] as String?;
      final categoryId = mapOpenFoodFactsCategory(categoryTags);
      return (
        name: name,
        brand: (brand?.isEmpty ?? true) ? null : brand,
        categoryId: categoryId,
        suggestedCategoryName:
            categoryId == null ? suggestCategoryName(categoryTags) : null,
        packageQuantity: package?.amount,
        packageUnit: package?.unit,
        imageUrl: (imageUrl?.isEmpty ?? true) ? null : imageUrl,
      );
    } catch (_) {
      return null; // offline ou timeout — segue o fluxo manual
    }
  }

  /// Baixa os bytes da foto do produto. Retorna null em qualquer falha —
  /// o item já foi salvo sem foto, isso é só um complemento opcional.
  static Future<Uint8List?> downloadImage(String url) async {
    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      return response.bodyBytes;
    } catch (_) {
      return null;
    }
  }
}
