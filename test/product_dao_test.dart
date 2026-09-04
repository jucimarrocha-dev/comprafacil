import 'package:comprafacil/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_db.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = createTestDb());
  tearDown(() => db.close());

  group('findOrCreateCategoryByName', () {
    test('cria categoria nova quando não existe', () async {
      final categoria =
          await db.productDao.findOrCreateCategoryByName('Churrasco');
      expect(categoria.name, 'Churrasco');

      final todas = await db.productDao.watchCategories().first;
      expect(todas.map((c) => c.name), contains('Churrasco'));
    });

    test('reaproveita categoria existente em vez de duplicar', () async {
      final primeira =
          await db.productDao.findOrCreateCategoryByName('Churrasco');
      final segunda =
          await db.productDao.findOrCreateCategoryByName('Churrasco');
      expect(segunda.id, primeira.id);

      final todas = await db.productDao.watchCategories().first;
      expect(todas.where((c) => c.name == 'Churrasco'), hasLength(1));
    });

    test('reaproveita ignorando maiúsculas/minúsculas', () async {
      final primeira =
          await db.productDao.findOrCreateCategoryByName('Churrasco');
      final segunda =
          await db.productDao.findOrCreateCategoryByName('churrasco');
      expect(segunda.id, primeira.id);
    });

    test('reaproveita categoria canônica já semeada em vez de duplicar', () async {
      final categoria =
          await db.productDao.findOrCreateCategoryByName('Bebidas');
      expect(categoria.id, 'c1000000-0000-4000-8000-000000000007');

      final todas = await db.productDao.watchCategories().first;
      expect(todas.where((c) => c.name == 'Bebidas'), hasLength(1));
    });
  });
}
