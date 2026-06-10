import 'package:comprafacil/core/utils/currency.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseCurrency', () {
    test('aceita vírgula pt-BR', () => expect(parseCurrency('7,50'), 7.50));
    test('aceita milhar pt-BR', () => expect(parseCurrency('1.234,56'), 1234.56));
    test('aceita ponto decimal', () => expect(parseCurrency('7.50'), 7.50));
    test('aceita inteiro', () => expect(parseCurrency('18'), 18));
    test('ignora R\$', () => expect(parseCurrency(r'R$ 9,90'), 9.90));
    test('vazio retorna null', () => expect(parseCurrency('  '), null));
  });
}
