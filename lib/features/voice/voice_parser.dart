/// Converte a fala transcrita em itens de lista.
/// Ex.: "adicionar leite, café e dois quilos de arroz"
///   → [(1, Leite), (1, Café), (2, Arroz)]
library;

const _numberWords = <String, double>{
  'um': 1, 'uma': 1,
  'dois': 2, 'duas': 2,
  'três': 3, 'tres': 3,
  'quatro': 4,
  'cinco': 5,
  'seis': 6,
  'sete': 7,
  'oito': 8,
  'nove': 9,
  'dez': 10,
  'meia dúzia': 6, 'meia duzia': 6,
  'uma dúzia': 12, 'uma duzia': 12,
};

final _prefixes = RegExp(
  r'^(adicionar?|adiciona|comprar?|compra|colocar?|coloca|anotar?|anota|'
  r'preciso de|por favor|lista)\s+',
);

final _unitWords = RegExp(
  r'^(quilos?|kg|gramas?|g|litros?|l|caixas?|pacotes?|latas?|garrafas?|'
  r'unidades?|dúzias?|duzias?)\s+(de\s+)?',
);

List<({double quantity, String name})> parseVoiceItems(String transcript) {
  var text = transcript.trim().toLowerCase();
  if (text.isEmpty) return const [];
  text = text.replaceFirst(_prefixes, '');

  final parts = text
      .split(RegExp(r'\s*,\s*|\s+e\s+|\s*;\s*'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty);

  final items = <({double quantity, String name})>[];
  for (var part in parts) {
    part = part.replaceFirst(_prefixes, '');
    var quantity = 1.0;

    // Número em dígitos: "2 kg de arroz", "3 leites"
    final digit = RegExp(r'^(\d+(?:[.,]\d+)?)\s+').firstMatch(part);
    if (digit != null) {
      quantity = double.parse(digit.group(1)!.replaceAll(',', '.'));
      part = part.substring(digit.end);
    } else {
      // Número por extenso: "dois quilos de arroz"
      for (final entry in _numberWords.entries) {
        if (part.startsWith('${entry.key} ')) {
          quantity = entry.value;
          part = part.substring(entry.key.length + 1);
          break;
        }
      }
    }

    // Remove unidade ("quilos de", "litros de", "caixas de"...)
    part = part.replaceFirst(_unitWords, '');
    part = part.replaceFirst(RegExp(r'^de\s+'), '').trim();
    if (part.isEmpty) continue;

    // Capitaliza
    final name = part[0].toUpperCase() + part.substring(1);
    items.add((quantity: quantity, name: name));
  }
  return items;
}
