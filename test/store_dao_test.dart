import 'package:comprafacil/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_db.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = createTestDb());
  tearDown(() => db.close());

  test('cria mercado com coordenada quando informada', () async {
    final store = await db.storeDao.findOrCreateByName(
      'Atacadão',
      lat: -23.55,
      lng: -46.63,
    );
    expect(store.lat, -23.55);
    expect(store.lng, -46.63);
  });

  test('cria mercado sem coordenada quando não informada', () async {
    final store = await db.storeDao.findOrCreateByName('Atacadão');
    expect(store.lat, isNull);
    expect(store.lng, isNull);
  });

  test('completa a coordenada de um mercado que ainda não tinha', () async {
    await db.storeDao.findOrCreateByName('Atacadão');
    final atualizado = await db.storeDao.findOrCreateByName(
      'Atacadão',
      lat: -23.55,
      lng: -46.63,
    );
    expect(atualizado.lat, -23.55);
    expect(atualizado.lng, -46.63);

    final todos = await db.storeDao.getAll();
    expect(todos, hasLength(1)); // não duplicou
  });

  test('não substitui coordenada que já existia', () async {
    await db.storeDao.findOrCreateByName(
      'Atacadão',
      lat: -23.55,
      lng: -46.63,
    );
    final segunda = await db.storeDao.findOrCreateByName(
      'Atacadão',
      lat: -23.99,
      lng: -46.99,
    );
    expect(segunda.lat, -23.55);
    expect(segunda.lng, -46.63);
  });
}
