import 'package:comprafacil/core/database/app_database.dart';
import 'package:comprafacil/core/location/nearest_store.dart';
import 'package:flutter_test/flutter_test.dart';

Store _store({
  required String id,
  required String name,
  double? lat,
  double? lng,
}) {
  final now = DateTime(2026);
  return Store(
    id: id,
    name: name,
    lat: lat,
    lng: lng,
    createdAt: now,
    updatedAt: now,
    isDirty: false,
  );
}

void main() {
  group('distanceMeters', () {
    test('mesmo ponto é distância zero', () {
      expect(distanceMeters(-23.55, -46.63, -23.55, -46.63), 0);
    });

    test('~1.1km entre dois pontos próximos (aprox. 0.01° de latitude)', () {
      // 1 grau de latitude ~= 111km, então 0.01° ~= 1.11km.
      final d = distanceMeters(-23.55, -46.63, -23.56, -46.63);
      expect(d, greaterThan(1000));
      expect(d, lessThan(1250));
    });
  });

  group('nearestStore', () {
    test('sem mercados conhecidos retorna null', () {
      expect(
        nearestStore(lat: -23.55, lng: -46.63, knownStores: const []),
        isNull,
      );
    });

    test('ignora mercados sem coordenada', () {
      final semCoordenada = _store(id: 's1', name: 'Sem GPS');
      expect(
        nearestStore(
          lat: -23.55,
          lng: -46.63,
          knownStores: [semCoordenada],
        ),
        isNull,
      );
    });

    test('escolhe o mais próximo entre vários', () {
      final perto = _store(
        id: 's1',
        name: 'Perto',
        lat: -23.551,
        lng: -46.631,
      );
      final longe = _store(
        id: 's2',
        name: 'Longe',
        lat: -23.9,
        lng: -46.9,
      );
      final resultado = nearestStore(
        lat: -23.55,
        lng: -46.63,
        knownStores: [longe, perto],
      );
      expect(resultado?.id, 's1');
    });

    test('fora do raio de busca retorna null', () {
      final distante = _store(
        id: 's1',
        name: 'Outra cidade',
        lat: -23.9,
        lng: -46.9,
      );
      expect(
        nearestStore(lat: -23.55, lng: -46.63, knownStores: [distante]),
        isNull,
      );
    });
  });

  group('nearbyStores', () {
    test('ordena do mais perto pro mais longe', () {
      final perto = _store(id: 's1', name: 'Perto', lat: -23.551, lng: -46.631);
      final medio = _store(id: 's2', name: 'Médio', lat: -23.56, lng: -46.63);
      final resultado = nearbyStores(
        lat: -23.55,
        lng: -46.63,
        knownStores: [medio, perto],
      );
      expect(resultado.map((s) => s.id), ['s1', 's2']);
    });

    test('ignora mercado fora do raio e sem coordenada', () {
      final perto = _store(id: 's1', name: 'Perto', lat: -23.551, lng: -46.631);
      final longe = _store(id: 's2', name: 'Longe', lat: -23.9, lng: -46.9);
      final semGps = _store(id: 's3', name: 'Sem GPS');
      final resultado = nearbyStores(
        lat: -23.55,
        lng: -46.63,
        knownStores: [perto, longe, semGps],
      );
      expect(resultado.map((s) => s.id), ['s1']);
    });

    test('respeita o limite', () {
      final lojas = [
        for (var i = 0; i < 8; i++)
          _store(
            id: 's$i',
            name: 'Loja $i',
            lat: -23.55 - (i * 0.0001),
            lng: -46.63,
          ),
      ];
      final resultado =
          nearbyStores(lat: -23.55, lng: -46.63, knownStores: lojas, limit: 3);
      expect(resultado, hasLength(3));
    });

    test('sem mercado perto retorna lista vazia', () {
      expect(
        nearbyStores(lat: -23.55, lng: -46.63, knownStores: const []),
        isEmpty,
      );
    });
  });
}
