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

  group('mapProductNameToCategory', () {
    test('nome vazio retorna null', () {
      expect(mapProductNameToCategory(''), isNull);
    });

    test('bate palavra-chave dentro do nome impresso no cupom', () {
      final id = mapProductNameToCategory('Leite Ninho Ze 1l');
      expect(id, 'c1000000-0000-4000-8000-000000000004');
    });

    test('nome sem palavra-chave conhecida retorna null', () {
      expect(mapProductNameToCategory('Xyz Abc 123'), isNull);
    });
  });

  group('suggestCategoryName', () {
    test('lista vazia retorna null', () {
      expect(suggestCategoryName([]), isNull);
    });

    test('usa a tag mais específica (última) e formata em título', () {
      final name = suggestCategoryName([
        'pt:produtos-para-animais',
        'pt:produtos-de-limpeza-para-animais',
      ]);
      expect(name, 'Produtos De Limpeza Para Animais');
    });

    test('tag vazia depois de remover o prefixo retorna null', () {
      expect(suggestCategoryName(['pt:']), isNull);
    });
  });
}
