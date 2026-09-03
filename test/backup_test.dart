import 'dart:convert';
import 'dart:io';

import 'package:comprafacil/core/backup/backup_service.dart';
import 'package:comprafacil/core/database/app_database.dart';
import 'package:comprafacil/features/shopping_list/data/drift_repositories.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_db.dart';

/// O backup é a rede de segurança contra perda de dados (migração que dá
/// errado, aparelho novo, sync que apaga o que não devia). Uma restauração
/// que falha em silêncio é pior que não ter backup.
void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('comprafacil_bkp'));
  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Grava o backup de [db] num arquivo e devolve o caminho.
  Future<String> dumpTo(AppDatabase db, String name) async {
    final data = await BackupService(db).buildBackupData();
    final file = File('${tmp.path}/$name.json');
    await file.writeAsString(jsonEncode(data));
    return file.path;
  }

  test('backup e restauração preservam listas, itens e preços', () async {
    final origem = createTestDb();
    final repo = DriftShoppingListRepository(origem);

    final listId = await repo.createList(name: 'Mercado', budget: 300);
    await repo.addItem(listId: listId, productName: 'Café');
    final item = (await repo.watchItems(listId).first).single;
    await repo.toggleItem(item.item.id, checked: true, unitPrice: 18.5);
    await repo.completeList(listId, storeName: 'Assaí');

    final path = await dumpTo(origem, 'backup');
    await origem.close();

    // Aparelho novo: banco zerado.
    final destino = createTestDb();
    expect(await destino.select(destino.shoppingLists).get(), isEmpty);

    await BackupService(destino).importFromJson(path);

    final listas = await destino.select(destino.shoppingLists).get();
    final itens = await destino.select(destino.listItems).get();
    final precos = await destino.select(destino.priceRecords).get();
    final produtos = await destino.select(destino.products).get();
    final lojas = await destino.select(destino.stores).get();

    expect(listas.single.name, 'Mercado');
    expect(listas.single.storeName, 'Assaí');
    expect(listas.single.status, ListStatus.done);
    expect(lojas.single.name, 'Assaí');
    expect(listas.single.storeId, lojas.single.id);
    expect(itens.single.unitPrice, 18.5);
    expect(produtos.single.name, 'Café');
    expect(precos.single.price, 18.5);
    // O carimbo de sync tem que sobreviver, senão o registro restaurado
    // perde todo desempate contra o servidor.
    expect(precos.single.updatedAt, isNotNull);

    await destino.close();
  });

  test('restauração preserva o tombstone de exclusão', () async {
    // Se o soft delete não sobrevive ao backup, restaurar RESSUSCITA o que
    // a pessoa apagou — e aí o sync espalha isso para a família.
    final origem = createTestDb();
    await origem.into(origem.reminders).insert(
          RemindersCompanion.insert(
            id: 'r1',
            title: 'Comprar ração',
            nextDate: DateTime(2026, 5, 1),
            createdAt: DateTime(2026, 4, 1),
          ),
        );
    await origem.reminderDao.deleteReminder('r1');
    final path = await dumpTo(origem, 'backup');
    await origem.close();

    final destino = createTestDb();
    await BackupService(destino).importFromJson(path);

    expect(await destino.reminderDao.getAll(), isEmpty);
    final todos = await destino.reminderDao.getAllIncludingDeleted();
    expect(todos.single.deletedAt, isNotNull);

    await destino.close();
  });

  test('importar duas vezes não duplica nada (upsert por id)', () async {
    final origem = createTestDb();
    final repo = DriftShoppingListRepository(origem);
    final listId = await repo.createList(name: 'Feira');
    await repo.addItem(listId: listId, productName: 'Banana');
    final path = await dumpTo(origem, 'backup');
    await origem.close();

    final destino = createTestDb();
    final service = BackupService(destino);
    await service.importFromJson(path);
    await service.importFromJson(path);

    expect((await destino.select(destino.shoppingLists).get()).length, 1);
    expect((await destino.select(destino.listItems).get()).length, 1);

    await destino.close();
  });
}
