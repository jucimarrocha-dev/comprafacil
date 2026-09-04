import 'package:comprafacil/features/scanner/data/nfce_parse_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NfceParsedReceipt.fromJson', () {
    // Formato real devolvido pela Edge Function `nfce-parse`, validado
    // campo a campo contra um cupom fiscal de verdade (18 itens) antes de
    // escrever o parser -- valores aqui são só um recorte representativo.
    final json = {
      'store': {
        'name': 'Supermercados Irani Ltda',
        'cnpj': '75.864.728/0003-22',
        'address': 'Av. Papagaios ,2100, Floresta, Cascavel, PR',
      },
      'items': [
        {
          'name': 'Leite Ninho Ze 1l',
          'code': '1213784',
          'quantity': 1,
          'unit': 'CX',
          'unitPrice': 7.99,
          'total': 7.99,
        },
        {
          'name': 'Cebola Kg',
          'code': '480029',
          'quantity': 0.415,
          'unit': 'KG',
          'unitPrice': 5.99,
          'total': 2.48,
        },
      ],
      'totals': {
        'itemCount': 2,
        'subtotal': 10.47,
        'discount': 1.0,
        'total': 9.47,
      },
      'payment': [
        {'method': 'Cartão de Crédito', 'value': 9.47},
      ],
      'note': {
        'number': '299737',
        'series': '16',
        'emittedAt': '03/09/2026 18:55:43',
        'protocol': '141261459806449',
        'accessKey': '41260975864728000322650160002997371165099935',
      },
    };

    test('lê mercado, itens e totais', () {
      final receipt = NfceParsedReceipt.fromJson(json);
      expect(receipt.storeName, 'Supermercados Irani Ltda');
      expect(receipt.storeCnpj, '75.864.728/0003-22');
      expect(receipt.items, hasLength(2));
      expect(receipt.items.first.name, 'Leite Ninho Ze 1l');
      expect(receipt.items.first.unitPrice, 7.99);
      expect(receipt.items.last.quantity, 0.415);
      expect(receipt.total, 9.47);
      expect(receipt.accessKey, '41260975864728000322650160002997371165099935');
    });

    test('campos ausentes viram null em vez de quebrar', () {
      final receipt = NfceParsedReceipt.fromJson(const {});
      expect(receipt.storeName, isNull);
      expect(receipt.items, isEmpty);
      expect(receipt.total, isNull);
    });

    test(
        'não quebra quando os mapas aninhados perdem o tipo genérico '
        '(reproduz o JSON decodificado numa isolate pelo supabase_flutter, '
        'onde Map<String, dynamic> vira só Map)', () {
      final Map<String, dynamic> semTipoGenerico = {
        'store': Map<dynamic, dynamic>.of({'name': 'Mercado X'}),
        'items': [
          Map<dynamic, dynamic>.of({'name': 'Leite', 'quantity': 1, 'unitPrice': 5.0}),
        ],
        'totals': Map<dynamic, dynamic>.of({'total': 5.0}),
        'note': Map<dynamic, dynamic>.of({'accessKey': '123'}),
      };

      final receipt = NfceParsedReceipt.fromJson(semTipoGenerico);
      expect(receipt.storeName, 'Mercado X');
      expect(receipt.items, hasLength(1));
      expect(receipt.items.single.name, 'Leite');
      expect(receipt.total, 5.0);
      expect(receipt.accessKey, '123');
    });
  });
}
