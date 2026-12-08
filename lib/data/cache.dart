import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/weather.dart';

/// Persists the last good bundle so the app can open instantly, even offline.
class WeatherCache {
  static const _key = 'cirra.weather.v1';

  Future<WeatherBundle?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return WeatherBundle.fromJson(map);
    } catch (_) {
      // A corrupt cache is not worth crashing over.
      await prefs.remove(_key);
      return null;
    }
  }

  Future<void> write(WeatherBundle bundle) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(bundle.toJson()));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
