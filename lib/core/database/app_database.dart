import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import 'daos/budget_dao.dart';
import 'daos/inventory_dao.dart';
import 'daos/product_dao.dart';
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
  ],
  daos: [ShoppingListDao, ProductDao, InventoryDao, BudgetDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'comprafacil'));

  /// Para testes: AppDatabase.forTesting(NativeDatabase.memory())
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedCategories();
        },
      );

  /// Categorias padrão, ordenadas pelo percurso típico de mercado.
  Future<void> _seedCategories() async {
    const uuid = Uuid();
    const seed = <(String, String, int)>[
      ('Hortifruti', '🥬', 1),
      ('Padaria', '🥖', 2),
      ('Açougue', '🥩', 3),
      ('Laticínios', '🥛', 4),
      ('Mercearia', '🌾', 5),
      ('Congelados', '🧊', 6),
      ('Bebidas', '🥤', 7),
      ('Limpeza', '🧴', 8),
      ('Higiene', '🧼', 9),
      ('Outros', '🛒', 99),
    ];
    await batch((b) {
      for (final (name, icon, order) in seed) {
        b.insert(
          categories,
          CategoriesCompanion.insert(
            id: uuid.v4(),
            name: name,
            icon: Value(icon),
            aisleOrder: Value(order),
          ),
        );
      }
    });
  }
}
