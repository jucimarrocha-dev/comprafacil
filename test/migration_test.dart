import 'dart:io';

import 'package:comprafacil/core/database/app_database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Testa a MIGRAÇÃO, não o schema novo.
///
/// Os outros testes sempre criam banco do zero (`onCreate`), então nunca
/// passam pelo `onUpgrade` — que é justamente o código que roda no celular
/// de quem já tem dados. Aqui montamos um banco na v7, com dados, e
/// deixamos o Drift migrar para a versão atual de verdade.
void main() {
  late Directory tmp;
  late File file;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('comprafacil_mig');
    file = File('${tmp.path}/test.sqlite');
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Cria um banco na v8, insere dados e depois REBOBINA para a v7:
  /// remove as colunas que a v8 adicionou e volta o user_version.
  /// Assim não precisamos manter um dump de DDL antigo à mão.
  Future<void> seedV7Database() async {
    final db = AppDatabase.forTesting(NativeDatabase(file));
    final product = await db.productDao.getOrCreate(name: 'Arroz');

    await db.into(db.priceRecords).insert(
          PriceRecordsCompanion.insert(
            id: 'price-1',
            productId: product.id,
            price: 25.90,
            storeName: const Value('Atacadão'),
            date: DateTime(2026, 3, 10),
            // updatedAt fica nulo de propósito: na v7 a coluna nem existia.
          ),
        );
    // Sem mercado — isolado da consolidação da v11, que também mexeria
    // no updatedAt e confundiria o teste do backfill da v8 abaixo.
    await db.into(db.priceRecords).insert(
          PriceRecordsCompanion.insert(
            id: 'price-2',
            productId: product.id,
            price: 12,
            date: DateTime(2026, 3, 15),
          ),
        );
    await db.into(db.monthlyBudgets).insert(
          MonthlyBudgetsCompanion.insert(
            id: 'budget-1',
            year: 2026,
            month: 3,
            limitValue: 1500,
          ),
        );
    await db.into(db.reminders).insert(
          RemindersCompanion.insert(
            id: 'reminder-1',
            title: 'Ração do cachorro',
            nextDate: DateTime(2026, 4, 1),
            createdAt: DateTime(2026, 3, 1),
          ),
        );
    await db.close();

    // Rebobina para a v7 — remove tudo que versões depois da v7
    // adicionaram, senão o onUpgrade tenta recriar coluna já existente.
    final raw = sqlite3.open(file.path);
    raw.execute('ALTER TABLE reminders DROP COLUMN deleted_at');
    raw.execute('ALTER TABLE monthly_budgets DROP COLUMN updated_at');
    raw.execute('ALTER TABLE price_records DROP COLUMN updated_at');
    raw.execute('ALTER TABLE products DROP COLUMN package_quantity');
    raw.execute('ALTER TABLE products DROP COLUMN package_unit');
    raw.execute('ALTER TABLE shopping_lists DROP COLUMN store_id');
    raw.execute('ALTER TABLE price_records DROP COLUMN store_id');
    raw.execute('DROP TABLE stores');
    raw.execute('PRAGMA user_version = 7');
    raw.close();
  }

  test('v7 → versão atual adiciona as colunas sem perder dados', () async {
    await seedV7Database();

    // Confere que a rebobinagem funcionou (senão o teste não testa nada).
    final before = sqlite3.open(file.path);
    expect(before.select('PRAGMA user_version').first.values.first, 7);
    final colsBefore = before
        .select('PRAGMA table_info(price_records)')
        .map((r) => r['name'] as String);
    expect(colsBefore, isNot(contains('updated_at')));
    before.close();

    // Abre com o app: o Drift roda o onUpgrade.
    final db = AppDatabase.forTesting(NativeDatabase(file));
    // Uma query qualquer força a abertura e a migração.
    final prices = await db.select(db.priceRecords).get();
    final budgets = await db.select(db.monthlyBudgets).get();
    final reminders = await db.reminderDao.getAllIncludingDeleted();

    final precoComMercado = prices.firstWhere((p) => p.id == 'price-1');
    final precoSemMercado = prices.firstWhere((p) => p.id == 'price-2');

    // Dados sobreviveram.
    expect(precoComMercado.price, 25.90);
    expect(budgets.single.limitValue, 1500);
    expect(reminders.single.title, 'Ração do cachorro');

    // Backfill: preço antigo (sem mercado, não tocado pela consolidação
    // da v11) herda a data da compra como carimbo, em vez de nascer nulo
    // e perder todo desempate contra o servidor.
    expect(precoSemMercado.updatedAt, DateTime(2026, 3, 15));

    // Colunas novas existem e estão utilizáveis.
    expect(reminders.single.deletedAt, isNull);
    expect(budgets.single.updatedAt, isNull);

    // v11: o mercado digitado ("Atacadão", sem storeId — a coluna nem
    // existia na v7) foi consolidado num Store real.
    final lojas = await db.select(db.stores).get();
    expect(lojas.single.name, 'Atacadão');
    expect(precoComMercado.storeId, lojas.single.id);

    await db.close();

    final after = sqlite3.open(file.path);
    expect(after.select('PRAGMA user_version').first.values.first, 11);
    after.close();
  });

  test('v10 → v11 consolida grafias diferentes do mesmo mercado', () async {
    // Simula dado de antes do storeId existir: duas grafias do mesmo
    // mercado, uma em cada tabela.
    final db = AppDatabase.forTesting(NativeDatabase(file));
    final product = await db.productDao.getOrCreate(name: 'Arroz');
    await db.into(db.shoppingLists).insert(
          ShoppingListsCompanion.insert(
            id: 'list-1',
            name: 'Mercado',
            createdAt: DateTime(2026, 1, 1),
            updatedAt: DateTime(2026, 1, 1),
            storeName: const Value('Atacadão'),
          ),
        );
    await db.into(db.priceRecords).insert(
          PriceRecordsCompanion.insert(
            id: 'price-1',
            productId: product.id,
            price: 10,
            storeName: const Value(' atacadão '), // grafia diferente
            date: DateTime(2026, 1, 1),
          ),
        );
    await db.close();

    // v11 não muda schema (as colunas já existem desde a v10) — só a
    // consolidação de dado. Basta recuar o user_version.
    final raw = sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 10');
    raw.close();

    final reopened = AppDatabase.forTesting(NativeDatabase(file));
    final lojas = await reopened.select(reopened.stores).get();
    expect(lojas, hasLength(1)); // as duas grafias viraram 1 mercado só

    final lista = await reopened.shoppingListDao.getList('list-1');
    final precos = await reopened.select(reopened.priceRecords).get();
    expect(lista!.storeId, lojas.single.id);
    expect(precos.single.storeId, lojas.single.id);
    // Consolidação marca isDirty pra subir o storeId no próximo sync.
    expect(lista.isDirty, isTrue);

    await reopened.close();
  });

  test('soft delete funciona logo após a migração', () async {
    await seedV7Database();
    final db = AppDatabase.forTesting(NativeDatabase(file));

    await db.reminderDao.deleteReminder('reminder-1');

    expect(await db.reminderDao.getAll(), isEmpty);
    final tombstone = (await db.reminderDao.getAllIncludingDeleted()).single;
    expect(tombstone.deletedAt, isNotNull);

    await db.close();
  });
}
