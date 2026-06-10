import 'package:intl/intl.dart';

final NumberFormat _currency =
    NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');

String formatCurrency(double value) => _currency.format(value);

/// Aceita "7,50" (pt-BR), "1.234,56" ou "7.50".
double? parseCurrency(String input) {
  final s = input.trim().replaceAll(r'R$', '').trim();
  if (s.isEmpty) return null;
  if (s.contains(',')) {
    return double.tryParse(s.replaceAll('.', '').replaceAll(',', '.'));
  }
  return double.tryParse(s);
}
