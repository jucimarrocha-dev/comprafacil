import 'package:geolocator/geolocator.dart';

/// Posição aproximada do aparelho. Best-effort de propósito: qualquer
/// falha (sem permissão, GPS desligado, timeout) devolve null e o
/// fluxo cai pro que já existia — digitar o mercado na mão.
abstract final class LocationService {
  static Future<({double lat, double lng})?> currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low, // aproximada é suficiente
          timeLimit: Duration(seconds: 8),
        ),
      );
      return (lat: position.latitude, lng: position.longitude);
    } catch (_) {
      return null;
    }
  }
}
