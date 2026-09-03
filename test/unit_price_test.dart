import 'package:comprafacil/core/utils/currency.dart';
import 'package:comprafacil/core/utils/unit_price.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('unitPriceLabel', () {
    test('embalagem em gramas vira preço por kg', () {
      final label = unitPriceLabel(
        price: 8.90,
        packageQuantity: 500,
        packageUnit: 'g',
      );
      expect(label, '${formatCurrency(17.80)}/kg');
    });

    test('embalagem em ml vira preço por L', () {
      final label = unitPriceLabel(
        price: 5,
        packageQuantity: 1000,
        packageUnit: 'ml',
      );
      expect(label, '${formatCurrency(5.00)}/L');
    });

    test('sem tamanho de embalagem retorna null', () {
      expect(
        unitPriceLabel(price: 8.90, packageQuantity: null, packageUnit: null),
        isNull,
      );
    });

    test('unidade desconhecida retorna null', () {
      expect(
        unitPriceLabel(price: 8.90, packageQuantity: 6, packageUnit: 'un'),
        isNull,
      );
    });
  });

  group('packageSizeLabel', () {
    test('gramas abaixo de 1kg mostra em g', () {
      expect(packageSizeLabel(500, 'g'), '500 g');
    });

    test('gramas a partir de 1000 mostra em kg', () {
      expect(packageSizeLabel(1500, 'g'), '1,5 kg');
    });

    test('quilo redondo não mostra decimal', () {
      expect(packageSizeLabel(2000, 'g'), '2 kg');
    });

    test('ml abaixo de 1000 mostra em ml', () {
      expect(packageSizeLabel(750, 'ml'), '750 ml');
    });

    test('ml a partir de 1000 mostra em L', () {
      expect(packageSizeLabel(1000, 'ml'), '1 L');
    });
  });
}
