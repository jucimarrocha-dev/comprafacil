/// Extrai o tamanho da embalagem do campo `quantity` da Open Food Facts
/// (texto livre, ex.: "500 g", "1,5 kg", "2x350ml") e normaliza para a
/// unidade base — g para peso, ml para volume. Retorna null se não achar
/// um peso/volume reconhecível (ex.: "6 unidades", "1 pacote").
final _quantityPattern = RegExp(
  r'(?:(\d+(?:[.,]\d+)?)\s*x\s*)?(\d+(?:[.,]\d+)?)\s*(kg|g|l|ml)\b',
);

({double amount, String unit})? parsePackageQuantity(String? raw) {
  if (raw == null) return null;
  final normalized = raw.toLowerCase().trim();
  if (normalized.isEmpty) return null;

  final match = _quantityPattern.firstMatch(normalized);
  if (match == null) return null;

  final multiplier =
      double.tryParse((match.group(1) ?? '1').replaceAll(',', '.')) ?? 1;
  final value = double.tryParse(match.group(2)!.replaceAll(',', '.'));
  if (value == null || value <= 0) return null;

  final total = multiplier * value;
  return switch (match.group(3)) {
    'kg' => (amount: total * 1000, unit: 'g'),
    'g' => (amount: total, unit: 'g'),
    'l' => (amount: total * 1000, unit: 'ml'),
    'ml' => (amount: total, unit: 'ml'),
    _ => null,
  };
}
