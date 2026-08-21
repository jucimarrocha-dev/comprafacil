import 'package:comprafacil/core/database/app_database.dart';
import 'package:comprafacil/features/inventory/data/drift_inventory_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late DriftInventoryRepository repo;

  setUp(() {
    db = createTestDb();
    repo = DriftInventoryRepository(db);
  });

  tearDown(() => db.close());

  test('removeFromInventory é soft delete e some da listagem', () async {
    final product = await db.productDao.getOrCreate(name: 'Arroz');
    await repo.addStock(product.id, 5);

    var list = await repo.watchInventory().first;
    expect(list.single.item.quantity, 5);

    await repo.removeFromInventory(list.single.item.id);

    expect(await repo.watchInventory().first, isEmpty);

    // A linha continua no banco (soft delete), só marcada como excluída.
    final raw = await (db.select(db.inventoryItems)
          ..where((t) => t.id.equals(list.single.item.id)))
        .getSingleOrNull();
    expect(raw, isNotNull);
    expect(raw!.deletedAt, isNotNull);
    // isDirty precisa ficar true para a exclusão subir no próximo sync —
    // um DELETE físico nunca marcaria isDirty e a exclusão não propagaria.
    expect(raw.isDirty, isTrue);
  });

  test('addStock após remover cria uma entrada nova (não ressuscita)', () async {
    final product = await db.productDao.getOrCreate(name: 'Feijão');
    await repo.addStock(product.id, 2);
    final first = (await repo.watchInventory().first).single;
    await repo.removeFromInventory(first.item.id);

    await repo.addStock(product.id, 3);
    final list = await repo.watchInventory().first;

    expect(list.single.item.quantity, 3);
    expect(list.single.item.id, isNot(first.item.id));
  });
}
