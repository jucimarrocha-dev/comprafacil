import 'package:comprafacil/features/scanner/data/off_category_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mapOpenFoodFactsCategory', () {
    test('lista vazia retorna null', () {
      expect(mapOpenFoodFactsCategory([]), isNull);
    });

    test('tag sem palavra-chave conhecida retorna null', () {
      expect(mapOpenFoodFactsCategory(['pt:produto-nao-mapeado']), isNull);
    });

    test('laticínios: leites e derivados', () {
      final id =
          mapOpenFoodFactsCategory(['pt:alimentos', 'pt:leites-e-derivados']);
      expect(id, 'c1000000-0000-4000-8000-000000000004');
    });

    test('bebidas: refrigerantes', () {
      final id = mapOpenFoodFactsCategory(['pt:bebidas', 'pt:refrigerantes']);
      expect(id, 'c1000000-0000-4000-8000-000000000007');
    });

    test('pet: ração', () {
      final id = mapOpenFoodFactsCategory(['pt:racoes-para-animais']);
      expect(id, 'c1000000-0000-4000-8000-000000000013');
    });

    test('bebê tem prioridade sobre mercearia (fórmula infantil)', () {
      final id = mapOpenFoodFactsCategory(['pt:formula-infantil']);
      expect(id, 'c1000000-0000-4000-8000-000000000014');
    });

    test('higiene: papel higiênico não cai em limpeza', () {
      final id = mapOpenFoodFactsCategory(['pt:papel-higienico']);
      expect(id, 'c1000000-0000-4000-8000-000000000009');
    });

    test('mercearia: catch-all de mantimentos', () {
      final id = mapOpenFoodFactsCategory(['pt:oleos-e-gorduras']);
      expect(id, 'c1000000-0000-4000-8000-000000000005');
    });
  });
}
