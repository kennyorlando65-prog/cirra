import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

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
  // Kept for API compatibility with callers that pass the weather client in;
  // reverse geocoding now uses BigDataCloud, not Open-Meteo's forward geocoder.
  // ignore: unused_field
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

  /// True when the phone has already granted location access, so a resume
  /// check can run without prompting the user again.
  Future<bool> hasPermission() async {
    try {
      final p = await Geolocator.checkPermission();
      return p == LocationPermission.always ||
          p == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  /// Real reverse geocoding.
  ///
  /// Open-Meteo's geocoder is forward-only: it matches place *names*, so
  /// sending it "6.52,3.37" always returned nothing and the app fell back to
  /// showing raw coordinates. BigDataCloud's reverse-geocode endpoint is free
  /// and keyless, and actually turns a point into a place name.
  ///
  /// If nothing usable comes back we return a clean human label — never a
  /// coordinate string.
  Future<String> _reverseName(double lat, double lon) async {
    try {
      final uri = Uri.https(
        'api.bigdatacloud.net',
        '/data/reverse-geocode-client',
        {
          'latitude': lat.toStringAsFixed(5),
          'longitude': lon.toStringAsFixed(5),
          'localityLanguage': 'en',
        },
      );
      final res = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body);
        if (j is Map<String, dynamic>) {
          String? pick(String k) {
            final v = j[k];
            if (v is String && v.trim().isNotEmpty) return v.trim();
            return null;
          }

          // Prefer the city, then the locality, then the state/region.
          final name = pick('city') ?? pick('locality') ?? pick('principalSubdivision');
          if (name != null) return name;
        }
      }
    } catch (_) {
      // Network down or the service is unhappy — fall through.
    }
    return 'Near you';
  }
}
