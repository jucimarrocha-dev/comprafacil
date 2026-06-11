// Substitui o template gerado pelo `flutter create`.
// Os testes reais do app estão nos demais arquivos desta pasta:
// - shopping_list_repository_test.dart
// - budget_repository_test.dart
// - reminder_repository_test.dart
// - currency_test.dart
import 'package:comprafacil/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('temas claro e escuro são Material 3', () {
    expect(AppTheme.light.useMaterial3, isTrue);
    expect(AppTheme.dark.useMaterial3, isTrue);
    expect(AppTheme.dark.colorScheme.brightness, Brightness.dark);
  });
}
