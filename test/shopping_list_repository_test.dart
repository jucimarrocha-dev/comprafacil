import 'package:comprafacil/core/database/app_database.dart';
import 'package:comprafacil/features/shopping_list/data/drift_repositories.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late DriftShoppingListRepository repo;
  late DriftProductRepository productRepo;

  setUp(() {
    db = createTestDb();
    repo = DriftShoppingListRepository(db);
    productRepo = DriftProductRepository(db);
  });

  tearDown(() => db.close());

  test('semeia categorias canônicas no onCreate', () async {
    final categories = await productRepo.watchCategories().first;
    expect(categories.length, kSeedCategories.length);
    expect(categories.any((c) => c.id == kOtherCategoryId), isTrue);
  });

  test(
      'addItem com unitPrice/checked cria item já marcado e com preço '
      '(importação de cupom fiscal)', () async {
    final listId = await repo.createList(name: 'Cupom');
    await repo.addItem(
      listId: listId,
      productName: 'Leite Ninho Ze 1l',
      quantity: 1,
      unitPrice: 7.99,
      checked: true,
    );

    final entry = (await repo.watchItems(listId).first).single;
    expect(entry.item.isChecked, isTrue);
    expect(entry.item.unitPrice, 7.99);
  });

  test('PriceRecord carimba updatedAt separado da data da compra', () async {
    final listId = await repo.createList(name: 'Mercado');
    await repo.addItem(listId: listId, productName: 'Açúcar');
    final entry = (await repo.watchItems(listId).first).single;
    await repo.toggleItem(entry.item.id, checked: true, unitPrice: 5);
    await repo.completeList(listId, storeName: 'Atacadão');

    final record = (await db.select(db.priceRecords).get()).single;
    expect(
      record.updatedAt,
      isNotNull,
      reason: 'o cursor do pull usa updatedAt; sem ele o registro não desce '
          'para os outros aparelhos',
    );
  });

  test('cria lista e reutiliza produto pelo nome (case-insensitive)',
      () async {
    final listA = await repo.createList(name: 'Mercado', budget: 100);
    await repo.addItem(listId: listA, productName: 'Café');

    final listB = await repo.createList(name: 'Outra');
    await repo.addItem(listId: listB, productName: 'café');

    final itemsA = await repo.watchItems(listA).first;
    final itemsB = await repo.watchItems(listB).first;
    expect(itemsA.single.product.id, itemsB.single.product.id);
  });

  test('concluir compra grava preço, mercado, estoque e status', () async {
    final listId = await repo.createList(name: 'Mercado');
    await repo.addItem(listId: listId, productName: 'Leite', quantity: 2);

    final entry = (await repo.watchItems(listId).first).single;
    await repo.toggleItem(entry.item.id, checked: true, unitPrice: 7.5);
    await repo.completeList(listId, storeName: 'Atacadão');

    final list = await db.shoppingListDao.getList(listId);
    expect(list!.status, ListStatus.done);
    expect(list.storeName, 'Atacadão');
    expect(list.completedAt, isNotNull);
    expect(list.storeId, isNotNull);

    final history = await productRepo.priceHistory(entry.product.id);
    expect(history.single.price, 7.5);
    expect(history.single.storeName, 'Atacadão');
    expect(history.single.storeId, list.storeId);

    final store = await db.storeDao.byName('Atacadão');
    expect(store, isNotNull);
    expect(store!.id, list.storeId);

    final stock = await db.inventoryDao.byProduct(entry.product.id);
    expect(stock!.quantity, 2);
  });

  test('duas compras no mesmo mercado reusam o mesmo Store (sem duplicar)',
      () async {
    final list1 = await repo.createList(name: 'Compra 1');
    await repo.addItem(listId: list1, productName: 'Feijão');
    final item1 = (await repo.watchItems(list1).first).single;
    await repo.toggleItem(item1.item.id, checked: true, unitPrice: 8);
    await repo.completeList(list1, storeName: 'Atacadão');

    final list2 = await repo.createList(name: 'Compra 2');
    await repo.addItem(listId: list2, productName: 'Açúcar');
    final item2 = (await repo.watchItems(list2).first).single;
    await repo.toggleItem(item2.item.id, checked: true, unitPrice: 5);
    // Grafia diferente: maiúscula e espaço nas pontas — mesmo mercado.
    await repo.completeList(list2, storeName: ' atacadão ');

    final l1 = await db.shoppingListDao.getList(list1);
    final l2 = await db.shoppingListDao.getList(list2);
    expect(l1!.storeId, l2!.storeId);

    final todasAsLojas = await db.select(db.stores).get();
    expect(todasAsLojas, hasLength(1));
  });

  test('remover é soft delete e restaurar desfaz', () async {
    final listId = await repo.createList(name: 'Mercado');
    await repo.addItem(listId: listId, productName: 'Pão');
    final entry = (await repo.watchItems(listId).first).single;

    await repo.removeItem(entry.item.id);
    expect(await repo.watchItems(listId).first, isEmpty);

    await repo.restoreItem(entry.item.id);
    expect((await repo.watchItems(listId).first).length, 1);
  });

  test('duplicar lista copia itens desmarcados e sem preço', () async {
    final listId = await repo.createList(name: 'Mensal', budget: 50);
    await repo.addItem(listId: listId, productName: 'Arroz');
    final entry = (await repo.watchItems(listId).first).single;
    await repo.toggleItem(entry.item.id, checked: true, unitPrice: 30);

    final copyId = await repo.duplicateList(listId);
    final copied = (await repo.watchItems(copyId).first).single;
    expect(copied.item.isChecked, isFalse);
    expect(copied.item.unitPrice, isNull);
    expect(copied.product.id, entry.product.id);
  });

  test('toda escrita marca isDirty (preparado para sync)', () async {
    final listId = await repo.createList(name: 'Mercado');
    final list = await db.shoppingListDao.getList(listId);
    expect(list!.isDirty, isTrue);
  });
}
