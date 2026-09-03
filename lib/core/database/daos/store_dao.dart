import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';

part 'store_dao.g.dart';

@DriftAccessor(tables: [Stores])
class StoreDao extends DatabaseAccessor<AppDatabase> with _$StoreDaoMixin {
  StoreDao(super.db);

  static const _uuid = Uuid();

  Stream<List<Store>> watchStores() => (select(stores)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch();

  /// Busca por nome exato, ignorando maiúsculas/minúsculas e espaços nas
  /// pontas — o suficiente pra não duplicar "Atacadão" e "atacadão ".
  Future<Store?> byName(String name) => (select(stores)
        ..where(
          (t) =>
              t.deletedAt.isNull() &
              t.name.lower().equals(name.trim().toLowerCase()),
        )
        ..limit(1))
      .getSingleOrNull();

  /// Reusa o mercado pelo nome ou cria um novo só com o nome — endereço,
  /// CNPJ e coordenada chegam depois (detecção por localização).
  Future<Store> findOrCreateByName(String name) async {
    final trimmed = name.trim();
    final existing = await byName(trimmed);
    if (existing != null) return existing;

    final now = DateTime.now();
    final store = Store(
      id: _uuid.v4(),
      name: trimmed,
      chain: null,
      address: null,
      cnpj: null,
      lat: null,
      lng: null,
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
      isDirty: true,
    );
    await into(stores).insert(store);
    return store;
  }
}
