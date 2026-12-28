import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/location_service.dart';
import 'data/repository.dart';

/// App-wide settings and the weather controller, in one place.
class AppState extends ChangeNotifier {
  static const _kFahrenheit = 'cirra.fahrenheit';
  static const _kPlace = 'cirra.place';
  static const _kLastFix = 'cirra.lastFixAt';
  static const _kConstellationLabels = 'cirra.constellationLabels';
  static const _kConstellationArt = 'cirra.constellationArt';
  static const _kNightVision = 'cirra.nightVision';

  /// How far you have to move before a resume re-detects your city.
  static const double _moveThresholdMetres = 5000;

  /// How old a GPS fix may be before a resume re-detects it.
  static const Duration _fixMaxAge = Duration(minutes: 15);

  final WeatherController weather;

  bool _fahrenheit;
  bool get fahrenheit => _fahrenheit;

  bool _constellationLabels;
  bool get constellationLabels => _constellationLabels;

  bool _constellationArt;
  bool get constellationArt => _constellationArt;

  bool _nightVision;
  bool get nightVision => _nightVision;

  SavedPlace? _place;
  SavedPlace? get place => _place;

  /// When the current GPS place was last confirmed by a real fix.
  DateTime? _lastFixAt;

  /// Guards against two resume checks running at once.
  bool _checkingLocation = false;

  AppState({
    required this.weather,
    required bool fahrenheit,
    bool constellationLabels = true,
    bool constellationArt = true,
    bool nightVision = false,
    SavedPlace? place,
    DateTime? lastFixAt,
  })  : _fahrenheit = fahrenheit,
        _constellationLabels = constellationLabels,
        _constellationArt = constellationArt,
        _nightVision = nightVision,
        _place = place,
        _lastFixAt = lastFixAt;

  /// Reads persisted settings, then starts the weather load.
  static Future<AppState> boot() async {
    final prefs = await SharedPreferences.getInstance();
    final fahrenheit = prefs.getBool(_kFahrenheit) ?? false;

    final constellationLabels = prefs.getBool(_kConstellationLabels) ?? true;
    final constellationArt = prefs.getBool(_kConstellationArt) ?? true;
    final nightVision = prefs.getBool(_kNightVision) ?? false;

    SavedPlace? place;
    final raw = prefs.getString(_kPlace);
    if (raw != null && raw.isNotEmpty) {
      try {
        place = SavedPlace.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // ignore a corrupt setting
      }
    }

    DateTime? lastFix;
    final fixRaw = prefs.getString(_kLastFix);
    if (fixRaw != null && fixRaw.isNotEmpty) {
      lastFix = DateTime.tryParse(fixRaw)?.toUtc();
    }

    return AppState(
      weather: WeatherController(),
      fahrenheit: fahrenheit,
      constellationLabels: constellationLabels,
      constellationArt: constellationArt,
      nightVision: nightVision,
      place: place,
      lastFixAt: lastFixAt,
    );
  }

  Future<void> setFahrenheit(bool value) async {
    if (_fahrenheit == value) return;
    _fahrenheit = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kFahrenheit, value);
    final b = weather.bundle;
    if (b != null) {
      await weather.onBundleUpdated?.call(b);
    }
  }

  Future<void> setConstellationLabels(bool value) async {
    if (_constellationLabels == value) return;
    _constellationLabels = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kConstellationLabels, value);
  }

  Future<void> setConstellationArt(bool value) async {
    if (_constellationArt == value) return;
    _constellationArt = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kConstellationArt, value);
  }

  Future<void> setNightVision(bool value) async {
    if (_nightVision == value) return;
    _nightVision = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNightVision, value);
  }

  Future<void> setPlace(SavedPlace place) async {
    _place = place;
    // A GPS place is only "confirmed" when it came from a real fix.
    if (place.isGps) {
      _lastFixAt = DateTime.now().toUtc();
    } else {
      // A manual search wins: auto GPS must not override it until the user
      // taps "Use my location" again.
      _lastFixAt = null;
    }
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPlace, jsonEncode(place.toJson()));
    if (_lastFixAt != null) {
      await prefs.setString(_kLastFix, _lastFixAt!.toIso8601String());
    } else {
      await prefs.remove(_kLastFix);
    }

    await weather.setPlace(place);
  }

  /// Re-runs GPS detection (used by "Use my location" in settings).
  Future<String?> useGps() async {
    final result = await weather.location.currentPlace();
    if (result.place != null) {
      await setPlace(result.place!);
      return null;
    }
    return result.problem ?? 'Could not get a location fix.';
  }

  /// Called when the app comes back to the foreground.
  ///
  /// Two things used to go stale here: a saved GPS place was never re-detected,
  /// and nothing refreshed on resume, so a traveller kept seeing the city they
  /// left. We now re-check GPS (only when permission is already granted, so we
  /// never prompt on resume) and refresh when the fix is old or you have moved.
  Future<void> onResume() async {
    if (_checkingLocation) return;
    _checkingLocation = true;
    try {
      final current = _place;

      // A manually chosen city is never overridden by GPS.
      if (current == null || !current.isGps) {
        await weather.refreshIfStale();
        return;
      }

      if (!await weather.location.hasPermission()) {
        await weather.refreshIfStale();
        return;
      }

      final fixAge = _lastFixAt == null
          ? null
          : DateTime.now().toUtc().difference(_lastFixAt!);
      final fixIsOld = fixAge == null || fixAge > _fixMaxAge;

      // Cheap path: the fix is recent, so just make sure the weather is fresh.
      if (!fixIsOld) {
        await weather.refreshIfStale();
        return;
      }

      final result = await weather.location.currentPlace();
      final fresh = result.place;
      if (fresh == null) {
        // No fix available right now — keep what we have, refresh the weather.
        await weather.refreshIfStale();
        return;
      }

      final moved = Geolocator.distanceBetween(
        current.latitude,
        current.longitude,
        fresh.latitude,
        fresh.longitude,
      );

      if (moved > _moveThresholdMetres) {
        // You travelled: follow you.
        await setPlace(fresh);
      } else {
        // Same place, just an old fix: record the confirmation and refresh.
        _lastFixAt = DateTime.now().toUtc();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kLastFix, _lastFixAt!.toIso8601String());
        await weather.refreshIfStale();
      }
    } finally {
      _checkingLocation = false;
    }
  }

  /// Pull-to-refresh: always refetches, regardless of age.
  Future<void> refreshNow() => weather.refresh();
}
