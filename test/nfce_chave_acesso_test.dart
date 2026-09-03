import 'package:comprafacil/features/scanner/data/nfce_chave_acesso.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseChaveAcesso', () {
    // Concatenação por segmento (não string pronta) pra não errar dígito
    // contando na mão: cUF(2) AAMM(4) CNPJ(14) mod(2) série(3) nNF(9)
    // tpEmis(1) cNF(8) cDV(1) = 44.
    const chave = '41' // cUF: Paraná
        '2603' // AAMM: 2026-03
        '12345678000199' // CNPJ
        '65' // modelo: NFC-e
        '001' // série
        '000012345' // nNF
        '1' // tpEmis
        '12345678' // cNF
        '0'; // cDV

    test('extrai todos os campos corretamente', () {
      final r = parseChaveAcesso(chave);
      expect(r, isNotNull);
      expect(r!.codigoUf, '41');
      expect(r.anoEmissao, 26);
      expect(r.mesEmissao, 3);
      expect(r.cnpjEmitente, '12345678000199');
      expect(r.modelo, '65');
      expect(r.serie, '001');
      expect(r.numero, '000012345');
      expect(r.isNfce, isTrue);
    });

    test('modelo 55 (NF-e) não é NFC-e', () {
      final nfe = '41260312345678000199' '55' '001000012345112345678' '0';
      final r = parseChaveAcesso(nfe);
      expect(r!.isNfce, isFalse);
    });

    test('menos de 44 dígitos retorna null', () {
      expect(parseChaveAcesso('123'), isNull);
    });

    test('mais de 44 dígitos retorna null', () {
      expect(parseChaveAcesso('${chave}9'), isNull);
    });

    test('caracteres não numéricos retornam null', () {
      expect(parseChaveAcesso('${chave.substring(0, 43)}X'), isNull);
    });
  });

  group('ufDoCodigo', () {
    test('códigos conhecidos', () {
      expect(ufDoCodigo('41'), 'PR');
      expect(ufDoCodigo('35'), 'SP');
      expect(ufDoCodigo('53'), 'DF');
    });

    test('código desconhecido retorna null (não adivinha)', () {
      expect(ufDoCodigo('99'), isNull);
    });
  });
}
