import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/budget_dao.dart';
import 'daos/inventory_dao.dart';
import 'daos/product_dao.dart';
import 'daos/reminder_dao.dart';
import 'daos/shopping_list_dao.dart';
import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Products,
    ShoppingLists,
    ListItems,
    InventoryItems,
    PriceRecords,
    MonthlyBudgets,
    Reminders,
  ],
  daos: [ShoppingListDao, ProductDao, InventoryDao, BudgetDao, ReminderDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'comprafacil'));

  /// Para testes: AppDatabase.forTesting(NativeDatabase.memory())
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedCategories();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // v2: sync — flags isDirty + ids canônicos de categorias.
            await m.addColumn(priceRecords, priceRecords.isDirty);
            await m.addColumn(monthlyBudgets, monthlyBudgets.isDirty);
            await _migrateToCanonicalCategoryIds();
          }
          if (from < 3) {
            // v3: mercado da compra (comparador de preços).
            await m.addColumn(shoppingLists, shoppingLists.storeName);
          }
          if (from < 4) {
            // v4: lembretes de compra.
            await m.createTable(reminders);
          }
          if (from < 5) {
            // v5: novas categorias seed (insere as que faltam).
            await _migrateToCanonicalCategoryIds();
          }
          if (from < 6) {
            // v6: updatedAt nos lembretes (resolução de conflito com o push).
            await m.addColumn(reminders, reminders.updatedAt);
          }
          if (from < 7) {
            // v7: soft delete no estoque (antes era DELETE físico e a
            // exclusão nunca propagava pelo sync).
            await m.addColumn(inventoryItems, inventoryItems.deletedAt);
          }
        },
      );

  /// Categorias padrão com ids canônicos (ver kSeedCategories).
  Future<void> _seedCategories() async {
    await batch((b) {
      for (final (id, name, icon, order) in kSeedCategories) {
        b.insert(
          categories,
          CategoriesCompanion.insert(
            id: id,
            name: name,
            icon: Value(icon),
            aisleOrder: Value(order),
          ),
        );
      }
    });
  }

  /// Apaga TODOS os dados locais (exclusão de conta) e repõe as
  /// categorias padrão.
  Future<void> wipeAllData() async {
    await transaction(() async {
      for (final table in allTables) {
        await customStatement('DELETE FROM ${table.actualTableName}');
      }
    });
    await _seedCategories();
  }

  /// Bancos criados na v1 semearam categorias com UUIDs aleatórios.
  /// Troca para os ids canônicos, atualizando os produtos que as referenciam.
  Future<void> _migrateToCanonicalCategoryIds() async {
    for (final (id, name, icon, order) in kSeedCategories) {
      final existing = await (select(categories)
            ..where((t) => t.name.equals(name))
            ..limit(1))
          .getSingleOrNull();
      if (existing == null) {
        await into(categories).insert(
          CategoriesCompanion.insert(
            id: id,
            name: name,
            icon: Value(icon),
            aisleOrder: Value(order),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      } else if (existing.id != id) {
        await (update(products)
              ..where((t) => t.categoryId.equals(existing.id)))
            .write(ProductsCompanion(categoryId: Value(id)));
        await (update(categories)..where((t) => t.id.equals(existing.id)))
            .write(CategoriesCompanion(id: Value(id)));
      }
    }
  }
}
