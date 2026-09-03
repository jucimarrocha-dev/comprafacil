import 'package:comprafacil/features/scanner/data/off_quantity_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parsePackageQuantity', () {
    test('null retorna null', () {
      expect(parsePackageQuantity(null), isNull);
    });

    test('vazio retorna null', () {
      expect(parsePackageQuantity(''), isNull);
    });

    test('gramas simples', () {
      final r = parsePackageQuantity('500 g');
      expect(r, (amount: 500.0, unit: 'g'));
    });

    test('quilos com vírgula decimal vira gramas', () {
      final r = parsePackageQuantity('1,5 kg');
      expect(r, (amount: 1500.0, unit: 'g'));
    });

    test('litro vira ml', () {
      final r = parsePackageQuantity('1 L');
      expect(r, (amount: 1000.0, unit: 'ml'));
    });

    test('mililitros sem espaço', () {
      final r = parsePackageQuantity('750ml');
      expect(r, (amount: 750.0, unit: 'ml'));
    });

    test('multipack: 2x500ml soma o total', () {
      final r = parsePackageQuantity('2x500ml');
      expect(r, (amount: 1000.0, unit: 'ml'));
    });

    test('unidade sem peso/volume retorna null', () {
      expect(parsePackageQuantity('6 unidades'), isNull);
      expect(parsePackageQuantity('1 pacote'), isNull);
    });
  });
}
