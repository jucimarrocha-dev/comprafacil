import 'package:comprafacil/features/voice/voice_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseVoiceItems', () {
    test('itens separados por vírgula e "e"', () {
      final items = parseVoiceItems('leite, café e açúcar');
      expect(items.map((i) => i.name), ['Leite', 'Café', 'Açúcar']);
      expect(items.every((i) => i.quantity == 1), isTrue);
    });

    test('remove verbo inicial', () {
      final items = parseVoiceItems('adicionar leite e pão');
      expect(items.map((i) => i.name), ['Leite', 'Pão']);
    });

    test('quantidade em dígito com unidade', () {
      final items = parseVoiceItems('2 kg de arroz');
      expect(items.single.name, 'Arroz');
      expect(items.single.quantity, 2);
    });

    test('quantidade por extenso', () {
      final items = parseVoiceItems('dois quilos de arroz e três leites');
      expect(items[0].name, 'Arroz');
      expect(items[0].quantity, 2);
      expect(items[1].name, 'Leites');
      expect(items[1].quantity, 3);
    });

    test('frase completa misturada', () {
      final items =
          parseVoiceItems('comprar leite, 2 caixas de sabão e cinco bananas');
      expect(items.length, 3);
      expect(items[0], (quantity: 1.0, name: 'Leite'));
      expect(items[1], (quantity: 2.0, name: 'Sabão'));
      expect(items[2], (quantity: 5.0, name: 'Bananas'));
    });

    test('vazio retorna lista vazia', () {
      expect(parseVoiceItems('   '), isEmpty);
    });
  });
}
