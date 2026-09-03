import 'currency.dart';

/// Preço por kg ou por L, formatado (ex.: "R\$ 17,80/kg"). Null se o
/// produto não tiver tamanho de embalagem conhecido — cadastro manual,
/// ou a Open Food Facts não informou.
String? unitPriceLabel({
  required double price,
  double? packageQuantity,
  String? packageUnit,
}) {
  if (packageQuantity == null || packageQuantity <= 0) return null;
  final suffix = switch (packageUnit) {
    'g' => '/kg',
    'ml' => '/L',
    _ => null,
  };
  if (suffix == null) return null;

  final pricePerBaseUnit = price / packageQuantity;
  return '${formatCurrency(pricePerBaseUnit * 1000)}$suffix';
}

/// Formata o tamanho da embalagem pra leitura (ex.: "500 g", "1,5 kg",
/// "1 L"). [amount] já vem normalizado em g ou ml.
String packageSizeLabel(double amount, String? unit) {
  final isWeight = unit == 'g';
  final isVolume = unit == 'ml';
  if (!isWeight && !isVolume) return '';

  if (amount >= 1000) {
    final big = amount / 1000;
    final text = big == big.roundToDouble()
        ? big.toStringAsFixed(0)
        : big.toStringAsFixed(1).replaceAll('.', ',');
    return '$text ${isWeight ? 'kg' : 'L'}';
  }
  final text =
      amount == amount.roundToDouble() ? amount.toStringAsFixed(0) : amount.toStringAsFixed(1);
  return '$text ${isWeight ? 'g' : 'ml'}';
}
