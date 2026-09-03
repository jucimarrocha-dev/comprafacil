import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/budget_dao.dart';
import 'daos/inventory_dao.dart';
import 'daos/product_dao.dart';
import 'daos/reminder_dao.dart';
import 'daos/shopping_list_dao.dart';
import 'daos/store_dao.dart';
import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Products,
    Stores,
    ShoppingLists,
    ListItems,
    InventoryItems,
    PriceRecords,
    MonthlyBudgets,
    Reminders,
  ],
  daos: [
    ShoppingListDao,
    ProductDao,
    InventoryDao,
    BudgetDao,
    ReminderDao,
    StoreDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'comprafacil'));

  /// Para testes: AppDatabase.forTesting(NativeDatabase.memory())
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 11;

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
          if (from < 8) {
            // v8: colunas que o protocolo de sync exigia e não existiam.
            // - lembretes: soft delete (o prune remoto apagava tudo de
            //   quem reinstalava o app)
            // - orçamento: updatedAt (não havia critério de desempate)
            // - preços: updatedAt separado da data da compra (o cursor
            //   do pull usava a data de negócio)
            await m.addColumn(reminders, reminders.deletedAt);
            await m.addColumn(monthlyBudgets, monthlyBudgets.updatedAt);
            await m.addColumn(priceRecords, priceRecords.updatedAt);
            // Registros existentes: adota a data da compra como carimbo
            // inicial, para não nascerem todos "mais antigos que tudo".
            await customStatement(
              'UPDATE price_records SET updated_at = date '
              'WHERE updated_at IS NULL',
            );
          }
          if (from < 9) {
            // v9: tamanho da embalagem (preço por kg/L no comparador).
            await m.addColumn(products, products.packageQuantity);
            await m.addColumn(products, products.packageUnit);
          }
          if (from < 10) {
            // v10: mercado vira entidade (nome, rede, CNPJ, lat/lng) em vez
            // de só um texto digitado. storeName continua existindo —
            // compras antigas não ganham storeId retroativamente aqui
            // (isso é consolidação, um passo à parte).
            await m.createTable(stores);
            await m.addColumn(shoppingLists, shoppingLists.storeId);
            await m.addColumn(priceRecords, priceRecords.storeId);
          }
          if (from < 11) {
            // v11: consolida os nomes de mercado digitados antes do
            // storeId existir — mesma regra que completeList já usa daqui
            // pra frente (agrupa por nome, sem espaço nas pontas, sem
            // diferenciar maiúscula/minúscula). Quanto mais tarde isso
            // rodasse, mais "Atacadão"/"atacadão "/"ATACADAO" diferentes
            // teria pra desfazer depois.
            await _consolidateHistoricalStores();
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

  /// Liga compras antigas (storeName sem storeId) a um Store real, uma
  /// entrada por nome distinto — reusa StoreDao.findOrCreateByName, a
  /// mesma regra de dedupe que completeList já usa daqui pra frente.
  ///
  /// Escopo: só o que já está NESTE aparelho. Histórico que ainda vai
  /// chegar por sync de outro device da família (versão antiga) não tem
  /// bug visível hoje — nada agrupa por storeId ainda, só por storeName —
  /// então fica de fora de propósito, para não arriscar dois devices
  /// resolvendo o mesmo nome pra Stores diferentes sem necessidade.
  Future<void> _consolidateHistoricalStores() async {
    final listNames = await (selectOnly(shoppingLists, distinct: true)
          ..addColumns([shoppingLists.storeName])
          ..where(
            shoppingLists.storeName.isNotNull() &
                shoppingLists.storeId.isNull(),
          ))
        .map((row) => row.read(shoppingLists.storeName)!)
        .get();
    final priceNames = await (selectOnly(priceRecords, distinct: true)
          ..addColumns([priceRecords.storeName])
          ..where(
            priceRecords.storeName.isNotNull() &
                priceRecords.storeId.isNull(),
          ))
        .map((row) => row.read(priceRecords.storeName)!)
        .get();

    for (final name in {...listNames, ...priceNames}) {
      if (name.trim().isEmpty) continue;
      final store = await storeDao.findOrCreateByName(name);
      final now = DateTime.now();
      await (update(shoppingLists)
            ..where(
              (t) => t.storeName.equals(name) & t.storeId.isNull(),
            ))
          .write(
        ShoppingListsCompanion(
          storeId: Value(store.id),
          updatedAt: Value(now),
          isDirty: const Value(true),
        ),
      );
      await (update(priceRecords)
            ..where(
              (t) => t.storeName.equals(name) & t.storeId.isNull(),
            ))
          .write(
        PriceRecordsCompanion(
          storeId: Value(store.id),
          updatedAt: Value(now),
          isDirty: const Value(true),
        ),
      );
    }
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
