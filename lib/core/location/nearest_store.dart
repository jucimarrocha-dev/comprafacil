import 'dart:math';

import '../database/app_database.dart';

/// Raio de busca do mercado mais próximo. Localização aproximada
/// (ACCESS_COARSE_LOCATION) tem margem de 1-3km — além disso o risco de
/// sugerir o mercado errado supera o de simplesmente não sugerir nada.
const kNearestStoreMaxMeters = 3000.0;

/// Distância aproximada em metros entre duas coordenadas (haversine).
/// Não precisa da exatidão de uma projeção geodésica real, só de servir
/// pra "isso é perto ou longe".
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const earthRadius = 6371000.0;
  final dLat = _toRad(lat2 - lat1);
  final dLng = _toRad(lng2 - lng1);
  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(_toRad(lat1)) * cos(_toRad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return earthRadius * c;
}

double _toRad(double deg) => deg * pi / 180;

/// Mercado conhecido mais próximo da posição atual, dentro do raio de
/// busca — null se nenhum tiver coordenada ou nenhum estiver perto o
/// bastante.
Store? nearestStore({
  required double lat,
  required double lng,
  required List<Store> knownStores,
}) {
  Store? closest;
  var closestDistance = double.infinity;
  for (final store in knownStores) {
    final storeLat = store.lat;
    final storeLng = store.lng;
    if (storeLat == null || storeLng == null) continue;
    final d = distanceMeters(lat, lng, storeLat, storeLng);
    if (d < closestDistance) {
      closestDistance = d;
      closest = store;
    }
  }
  if (closest == null || closestDistance > kNearestStoreMaxMeters) {
    return null;
  }
  return closest;
}

/// Mercados conhecidos dentro do raio de busca, do mais perto pro mais
/// longe — usado pra deixar o usuário escolher em vez de assumir que o
/// mais próximo é sempre o certo (localização aproximada erra endereço
/// vizinho com facilidade).
List<Store> nearbyStores({
  required double lat,
  required double lng,
  required List<Store> knownStores,
  int limit = 5,
}) {
  final withDistance = <(Store, double)>[];
  for (final store in knownStores) {
    final storeLat = store.lat;
    final storeLng = store.lng;
    if (storeLat == null || storeLng == null) continue;
    final d = distanceMeters(lat, lng, storeLat, storeLng);
    if (d <= kNearestStoreMaxMeters) withDistance.add((store, d));
  }
  withDistance.sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (store, _) in withDistance.take(limit)) store];
}
