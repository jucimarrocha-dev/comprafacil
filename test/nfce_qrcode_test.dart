import 'package:comprafacil/features/scanner/data/nfce_qrcode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseNfceQrCode', () {
    const chave = '41' '2603' '12345678000199' '65' '001' '000012345'
        '1' '12345678' '0';

    test('URL de produção (versão online, só chave|versão|ambiente)', () {
      final r = parseNfceQrCode(
        'http://www.fazenda.pr.gov.br/nfce/qrcode?p=$chave|3|1',
      );
      expect(r, isNotNull);
      expect(r!.chaveAcesso, chave);
      expect(r.versao, '3');
      expect(r.ambiente, '1');
      expect(r.isProducao, isTrue);
    });

    test('URL de homologação (ambiente 2) não é produção', () {
      final r = parseNfceQrCode(
        'http://www.fazenda.pr.gov.br/nfce/qrcode?p=$chave|3|2',
      );
      expect(r!.isProducao, isFalse);
    });

    test('URL offline (com dia, valor, assinatura) também reconhece', () {
      final r = parseNfceQrCode(
        'http://www.fazenda.pr.gov.br/nfce/qrcode'
        '?p=$chave|3|1|15|89.90|1|12345678000199|abc123def456',
      );
      expect(r!.chaveAcesso, chave);
    });

    test('código de barras comum (não é URL) retorna null', () {
      expect(parseNfceQrCode('7891000100103'), isNull);
    });

    test('URL sem o parâmetro p retorna null', () {
      expect(
        parseNfceQrCode('http://www.fazenda.pr.gov.br/nfce/qrcode'),
        isNull,
      );
    });

    test('chave com menos de 44 dígitos no parâmetro p retorna null', () {
      expect(
        parseNfceQrCode('http://www.fazenda.pr.gov.br/nfce/qrcode?p=123|3|1'),
        isNull,
      );
    });

    test('texto vazio retorna null', () {
      expect(parseNfceQrCode(''), isNull);
    });
  });
}
