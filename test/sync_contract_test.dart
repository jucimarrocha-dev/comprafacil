import 'package:comprafacil/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_db.dart';

/// Quatro tabelas já entraram no sync sem as colunas que o protocolo exige
/// — estoque, lembretes, orçamento e preços — e cada uma virou uma forma
/// diferente de perder dados. A regra estava só em prosa no CLAUDE.md.
///
/// Aqui ela vira executável: toda tabela precisa declarar como participa
/// do sync, e o schema precisa bater com a declaração.
enum SyncCol {
  /// Carimbo de alteração. Sem ele não existe desempate (last-write-wins)
  /// e o pull sobrescreve o local sem critério.
  updatedAt('updated_at'),

  /// Tombstone. Sem ele a exclusão não viaja: ou nunca sobe, ou o registro
  /// ressuscita no próximo pull.
  deletedAt('deleted_at'),

  /// Fila de saída. Sem ele a alteração local nunca é empurrada.
  isDirty('is_dirty');

  const SyncCol(this.column);
  final String column;
}

/// O contrato de cada tabela. Mexer aqui é uma decisão consciente.
const _contract = <String, Set<SyncCol>>{
  // Ids canônicos, empurradas inteiras a cada push e nunca excluídas
  // pelo app — não precisam de fila nem de tombstone.
  'categories': {},

  'products': {SyncCol.updatedAt, SyncCol.deletedAt, SyncCol.isDirty},
  'stores': {SyncCol.updatedAt, SyncCol.deletedAt, SyncCol.isDirty},
  'shopping_lists': {SyncCol.updatedAt, SyncCol.deletedAt, SyncCol.isDirty},
  'list_items': {SyncCol.updatedAt, SyncCol.deletedAt, SyncCol.isDirty},
  'inventory_items': {SyncCol.updatedAt, SyncCol.deletedAt, SyncCol.isDirty},

  // Histórico append-only: registro de preço não é editado nem excluído,
  // só acrescentado. updatedAt existe como CURSOR do pull, separado de
  // `date` (a data da compra, que pode ser retroativa).
  'price_records': {SyncCol.updatedAt, SyncCol.isDirty},

  // Um registro por mês; o app não exclui, só altera o limite.
  'monthly_budgets': {SyncCol.updatedAt, SyncCol.isDirty},

  // Protocolo próprio (por usuário, com o servidor avançando o disparo):
  // não usa a fila isDirty, mas precisa de carimbo e de tombstone.
  'reminders': {SyncCol.updatedAt, SyncCol.deletedAt},
};

void main() {
  late AppDatabase db;

  setUp(() => db = createTestDb());
  tearDown(() => db.close());

  test('toda tabela declara como participa do sync', () {
    final noBanco = db.allTables.map((t) => t.actualTableName).toSet();
    final declaradas = _contract.keys.toSet();

    expect(
      noBanco.difference(declaradas),
      isEmpty,
      reason: 'Tabela nova sem contrato de sync declarado. Adicione em '
          '_contract dizendo quais colunas ela precisa (ou {} se não '
          'sincroniza). Foi exatamente essa decisão implícita que gerou os '
          'bugs de estoque, lembretes, orçamento e preços.',
    );
    expect(
      declaradas.difference(noBanco),
      isEmpty,
      reason: 'Contrato declara tabela que não existe mais no schema.',
    );
  });

  test('cada tabela tem as colunas que seu contrato exige', () {
    for (final table in db.allTables) {
      final nome = table.actualTableName;
      final exigidas = _contract[nome];
      if (exigidas == null) continue; // coberto pelo teste acima

      final colunas = table.$columns.map((c) => c.name).toSet();
      for (final exigida in exigidas) {
        expect(
          colunas,
          contains(exigida.column),
          reason: 'Tabela `$nome` sincroniza mas não tem '
              '`${exigida.column}`. ${_porque(exigida)}',
        );
      }
    }
  });
}

String _porque(SyncCol col) => switch (col) {
      SyncCol.updatedAt =>
        'Sem carimbo o pull sobrescreve a alteração local sem desempate.',
      SyncCol.deletedAt =>
        'Sem tombstone a exclusão não propaga e o registro ressuscita.',
      SyncCol.isDirty =>
        'Sem a fila a alteração local nunca é empurrada para o servidor.',
    };
