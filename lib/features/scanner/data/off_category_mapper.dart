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
  return _matchKeywords(normalized);
}

/// Mesma heurística, mas contra o NOME do produto em vez de tags da OFF --
/// usado quando não há tag nenhuma (ex.: item de nota fiscal, que só traz
/// a descrição impressa no cupom).
String? mapProductNameToCategory(String name) {
  if (name.trim().isEmpty) return null;
  return _matchKeywords([name.toLowerCase()]);
}

String? _matchKeywords(List<String> haystacks) {
  for (final entry in _categoryKeywords.entries) {
    final id = _categoryIdByName[entry.key];
    if (id == null) continue;
    for (final text in haystacks) {
      if (entry.value.any(text.contains)) return id;
    }
  }
  return null;
}

/// Quando nenhuma palavra-chave bate, sugere um nome de categoria legível
/// a partir da tag mais específica da Open Food Facts (a taxonomia da OFF
/// vem do mais genérico pro mais específico, então a última tag costuma
/// ser a mais útil) -- em vez de cair sempre em "Outros", isso alimenta o
/// cadastro automático (`findOrCreateCategoryByName`).
String? suggestCategoryName(List<String> tags) {
  if (tags.isEmpty) return null;
  final raw = tags.last.replaceFirst('pt:', '').trim();
  if (raw.isEmpty) return null;
  final words = raw.split('-').where((w) => w.isNotEmpty);
  if (words.isEmpty) return null;
  return words.map((w) => w[0].toUpperCase() + w.substring(1)).join(' ');
}
