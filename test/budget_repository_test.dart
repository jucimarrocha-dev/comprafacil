import 'package:comprafacil/core/database/app_database.dart';
import 'package:comprafacil/features/budget/data/drift_budget_repository.dart';
import 'package:comprafacil/features/shopping_list/data/drift_repositories.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late DriftBudgetRepository budgetRepo;
  late DriftShoppingListRepository listRepo;

  setUp(() {
    db = createTestDb();
    budgetRepo = DriftBudgetRepository(db);
    listRepo = DriftShoppingListRepository(db);
  });

  tearDown(() => db.close());

  test('setLimit cria e depois atualiza o mesmo mês', () async {
    await budgetRepo.setLimit(2026, 6, 1000);
    var budget = await budgetRepo.watchBudget(2026, 6).first;
    expect(budget!.limitValue, 1000);

    await budgetRepo.setLimit(2026, 6, 1200);
    budget = await budgetRepo.watchBudget(2026, 6).first;
    expect(budget!.limitValue, 1200);
  });

  test('setLimit carimba updatedAt (necessário para o sync desempatar)',
      () async {
    await budgetRepo.setLimit(2026, 7, 800);
    final criado = await budgetRepo.watchBudget(2026, 7).first;
    expect(
      criado!.updatedAt,
      isNotNull,
      reason: 'sem updatedAt o pull sobrescreve o valor local sem critério',
    );
    expect(criado.isDirty, isTrue);

    // O banco persiste datas com precisão de segundos, então envelhecemos
    // o registro à mão em vez de dormir 1s no teste.
    final ontem = DateTime.now().subtract(const Duration(days: 1));
    await db.budgetDao.updateBudget(
      criado.id,
      MonthlyBudgetsCompanion(updatedAt: Value(ontem)),
    );

    await budgetRepo.setLimit(2026, 7, 900);
    final alterado = await budgetRepo.watchBudget(2026, 7).first;
    expect(alterado!.limitValue, 900);
    expect(
      alterado.updatedAt!.isAfter(ontem),
      isTrue,
      reason: 'editar o limite precisa avançar o carimbo, senão a alteração '
          'perde o desempate contra o servidor',
    );
  });

  test('gasto do mês soma apenas compras concluídas', () async {
    final now = DateTime.now();

    // Compra concluída: 2 x 10 = 20
    final done = await listRepo.createList(name: 'Concluída');
    await listRepo.addItem(listId: done, productName: 'Arroz', quantity: 2);
    final entry = (await listRepo.watchItems(done).first).single;
    await listRepo.toggleItem(entry.item.id, checked: true, unitPrice: 10);
    await listRepo.completeList(done);

    // Compra em andamento: não conta
    final open = await listRepo.createList(name: 'Aberta');
    await listRepo.addItem(listId: open, productName: 'Feijão');
    final openEntry = (await listRepo.watchItems(open).first).single;
    await listRepo.toggleItem(openEntry.item.id, checked: true, unitPrice: 99);

    final spend =
        await budgetRepo.watchMonthlySpend(now.year, now.month).first;
    expect(spend, 20);
  });

  test('gasto por categoria e por mercado', () async {
    final now = DateTime.now();
    final listId = await listRepo.createList(name: 'Mercado');
    await listRepo.addItem(listId: listId, productName: 'Leite');
    final entry = (await listRepo.watchItems(listId).first).single;
    await listRepo.toggleItem(entry.item.id, checked: true, unitPrice: 8);
    await listRepo.completeList(listId, storeName: 'Atacadão');

    final byCategory =
        await budgetRepo.watchSpendByCategory(now.year, now.month).first;
    expect(byCategory.single.total, 8);

    final byStore =
        await budgetRepo.watchSpendByStore(now.year, now.month).first;
    expect(byStore.single.store, 'Atacadão');
    expect(byStore.single.total, 8);
  });

  test('compra arquivada continua contando no gasto do mês', () async {
    // Reproduz o bug real: archiveOldCompleted() arquiva compras concluídas
    // há mais de 24h só pra sumir da tela inicial -- isso não pode apagar
    // o gasto já feito dos relatórios/orçamento (nem das sugestões
    // preditivas de lembrete, testadas à parte). Filtrar só por `done`
    // fazia o total cair pra zero um dia depois de toda compra.
    final now = DateTime.now();
    final listId = await listRepo.createList(name: 'Arquivada');
    await listRepo.addItem(listId: listId, productName: 'Café', quantity: 1);
    final entry = (await listRepo.watchItems(listId).first).single;
    await listRepo.toggleItem(entry.item.id, checked: true, unitPrice: 15);
    await listRepo.completeList(listId);
    await listRepo.setStatus(listId, ListStatus.archived);

    final spend =
        await budgetRepo.watchMonthlySpend(now.year, now.month).first;
    expect(spend, 15);

    final byCategory =
        await budgetRepo.watchSpendByCategory(now.year, now.month).first;
    expect(byCategory.single.total, 15);
  });
}
