import '../../../core/database/tables.dart' show kSeedCategories;

final _categoryIdByName = {
  for (final (id, name, _, _) in kSeedCategories) name: id,
};

/// Heurística por palavra-chave sobre `categories_tags_pt` da Open Food
/// Facts. Não é exaustiva — só reduz a correção manual; o usuário sempre
/// pode trocar a categoria sugerida no dropdown.
///
/// Ordem importa: categorias mais específicas vêm primeiro para não
/// perder pra palavras genéricas de Mercearia (óleo, sal, açúcar...).
final _categoryKeywords = <String, List<String>>{
  'Bebê': ['bebe', 'fralda', 'formula-infantil', 'papinha'],
  'Pet': ['animal', 'animais', 'racao', 'racoes', 'petisco'],
  'Farmácia': ['medicamento', 'farmacia', 'vitamina', 'suplemento', 'remedio'],
  'Higiene': [
    'higiene',
    'creme-dental',
    'shampoo',
    'sabonete',
    'desodorante',
    'absorvente',
    'papel-higienico',
  ],
  'Limpeza': [
    'limpeza',
    'detergente',
    'sabao-em-po',
    'amaciante',
    'desinfetante',
    'alvejante',
  ],
  'Congelados': ['congelado', 'sorvete'],
  'Frios e embutidos': [
    'embutido',
    'frios',
    'presunto',
    'salsicha',
    'mortadela',
    'linguica',
    'bacon',
  ],
  'Açougue': ['carne', 'frango', 'aves', 'bovino', 'suino', 'peixe', 'acougue'],
  'Laticínios': [
    'leite',
    'iogurte',
    'queijo',
    'manteiga',
    'laticinio',
    'requeijao',
  ],
  'Hortifruti': ['fruta', 'legume', 'verdura', 'hortalica'],
  'Padaria': ['pao', 'padaria', 'bolo'],
  'Doces e snacks': [
    'doce',
    'chocolate',
    'bala',
    'snack',
    'salgadinho',
    'biscoito',
    'bolacha',
    'bombom',
  ],
  'Bebidas': [
    'bebida',
    'refrigerante',
    'suco',
    'cerveja',
    'agua',
    'cafe',
    'cha',
    'energetico',
  ],
  'Utilidades e bazar': ['utilidade', 'descartavel', 'bazar'],
  'Mercearia': [
    'mercearia',
    'cereal',
    'massa',
    'arroz',
    'feijao',
    'oleo',
    'tempero',
    'farinha',
    'conserva',
    'molho',
    'acucar',
  ],
};

/// Mapeia as tags de categoria da Open Food Facts para o id canônico de
/// uma categoria do app, ou null se nenhuma palavra-chave bater.
String? mapOpenFoodFactsCategory(List<String> tags) {
  if (tags.isEmpty) return null;
  final normalized =
      tags.map((t) => t.replaceFirst('pt:', '').toLowerCase()).toList();

  for (final entry in _categoryKeywords.entries) {
    final id = _categoryIdByName[entry.key];
    if (id == null) continue;
    for (final tag in normalized) {
      if (entry.value.any(tag.contains)) return id;
    }
  }
  return null;
}
