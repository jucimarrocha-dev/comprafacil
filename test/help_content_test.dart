import 'package:comprafacil/core/help/help_content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Uma chave errada aqui é um HelpButton mudo em produção: o assert do
  // widget só dispara em debug, e o release engole silenciosamente.
  // Espelha os tópicos usados nos AppBars das telas.
  const topicosUsados = {
    'lists',
    'inventory',
    'prices',
    'budget',
    'reports',
    'list_detail',
    'family',
    'reminders',
  };

  test('todo tópico usado em uma tela existe em kHelpContent', () {
    for (final topico in topicosUsados) {
      expect(
        kHelpContent.containsKey(topico),
        isTrue,
        reason: 'Tópico "$topico" está numa tela mas falta em kHelpContent',
      );
    }
  });

  test('todo conteúdo tem título e corpo não vazios', () {
    for (final entry in kHelpContent.entries) {
      expect(entry.value.title, isNotEmpty, reason: entry.key);
      expect(entry.value.body, isNotEmpty, reason: entry.key);
    }
  });
}
