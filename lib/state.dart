import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/location_service.dart';
import 'data/repository.dart';

/// App-wide settings and the weather controller, in one place.
class AppState extends ChangeNotifier {
  static const _kFahrenheit = 'cirra.fahrenheit';
  static const _kPlace = 'cirra.place';

  final WeatherController weather;

  bool _fahrenheit;
  bool get fahrenheit => _fahrenheit;

  SavedPlace? _place;
  SavedPlace? get place => _place;

  AppState({
    required this.weather,
    required bool fahrenheit,
    SavedPlace? place,
  })  : _fahrenheit = fahrenheit,
        _place = place;

  /// Reads persisted settings, then starts the weather load.
  static Future<AppState> boot() async {
    final prefs = await SharedPreferences.getInstance();
    final fahrenheit = prefs.getBool(_kFahrenheit) ?? false;

    SavedPlace? place;
    final raw = prefs.getString(_kPlace);
    if (raw != null && raw.isNotEmpty) {
      try {
        place = SavedPlace.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // ignore a corrupt setting
      }
    }

    return AppState(
      weather: WeatherController(),
      fahrenheit: fahrenheit,
      place: place,
    );
  }

  Future<void> setFahrenheit(bool value) async {
    if (_fahrenheit == value) return;
    _fahrenheit = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kFahrenheit, value);
  }

  Future<void> setPlace(SavedPlace place) async {
    _place = place;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPlace, jsonEncode(place.toJson()));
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
}
