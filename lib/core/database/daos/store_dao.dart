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

  /// Todos os mercados conhecidos — usado pra achar o mais próximo da
  /// posição atual (não dá pra fazer isso em SQL sem uma extensão geo).
  Future<List<Store>> getAll() =>
      (select(stores)..where((t) => t.deletedAt.isNull())).get();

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

  /// Reusa o mercado pelo nome ou cria um novo. Se [lat]/[lng] vierem (a
  /// pessoa concluiu a compra com localização disponível) e o mercado
  /// ainda não tiver coordenada, grava — é assim que mercados existentes
  /// ganham posição com o tempo, sem precisar de cadastro manual.
  Future<Store> findOrCreateByName(
    String name, {
    double? lat,
    double? lng,
  }) async {
    final trimmed = name.trim();
    final existing = await byName(trimmed);
    if (existing != null) {
      if (lat != null && lng != null && existing.lat == null) {
        final updated = existing.copyWith(
          lat: Value(lat),
          lng: Value(lng),
          updatedAt: DateTime.now(),
          isDirty: true,
        );
        await update(stores).replace(updated);
        return updated;
      }
      return existing;
    }

    final now = DateTime.now();
    final store = Store(
      id: _uuid.v4(),
      name: trimmed,
      chain: null,
      address: null,
      cnpj: null,
      lat: lat,
      lng: lng,
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
      isDirty: true,
    );
    await into(stores).insert(store);
    return store;
  }
}
