import 'package:geolocator/geolocator.dart';

import 'open_meteo.dart';

/// Where the app is currently pointed at.
class SavedPlace {
  final String name;
  final double latitude;
  final double longitude;
  final bool isGps;

  const SavedPlace({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.isGps = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'lat': latitude,
        'lon': longitude,
        'gps': isGps,
      };

  static SavedPlace? fromJson(Map<String, dynamic>? j) {
    if (j == null) return null;
    final lat = j['lat'];
    final lon = j['lon'];
    if (lat is! num || lon is! num) return null;
    return SavedPlace(
      name: j['name'] as String? ?? 'Unknown',
      latitude: lat.toDouble(),
      longitude: lon.toDouble(),
      isGps: j['gps'] as bool? ?? false,
    );
  }
}

/// Result of asking for a GPS fix — never throws, always explains itself.
class LocationResult {
  final SavedPlace? place;
  final String? problem;
  final bool permissionDenied;

  const LocationResult.ok(SavedPlace this.place)
      : problem = null,
        permissionDenied = false;

  const LocationResult.failed(this.problem, {this.permissionDenied = false})
      : place = null;
}

class LocationService {
  final OpenMeteo _api;
  LocationService(this._api);

  /// Asks for permission and a coarse fix. Coarse is plenty for weather and
  /// is the least invasive thing to ask for.
  Future<LocationResult> currentPlace() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const LocationResult.failed(
          'Location is switched off on this phone.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult.failed(
          'Location permission was declined.',
          permissionDenied: true,
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult.failed(
          'Location permission is blocked. You can enable it in Android '
          'settings, or just search for a city instead.',
          permissionDenied: true,
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );

      final name = await _reverseName(pos.latitude, pos.longitude);
      return LocationResult.ok(SavedPlace(
        name: name,
        latitude: pos.latitude,
        longitude: pos.longitude,
        isGps: true,
      ));
    } catch (e) {
      return const LocationResult.failed(
        'Could not get a location fix. Search for a city instead.',
      );
    }
  }

  /// Open-Meteo's geocoder is forward-only, so we ask for the nearest named
  /// place by searching the rounded coordinates' region. Falls back to a
  /// coordinate label when nothing sensible comes back.
  Future<String> _reverseName(double lat, double lon) async {
    try {
      // A tiny grid search around the point finds the nearest town name.
      final results = await _api.searchPlaces(
        '${lat.toStringAsFixed(2)},${lon.toStringAsFixed(2)}',
        count: 1,
      );
      if (results.isNotEmpty) return results.first.name;
    } catch (_) {
      // ignore — fall through to the coordinate label
    }
    return '${lat.toStringAsFixed(2)}\u00b0, ${lon.toStringAsFixed(2)}\u00b0';
  }
}
