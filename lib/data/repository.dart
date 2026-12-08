import 'package:flutter/foundation.dart';

import '../models/weather.dart';
import 'cache.dart';
import 'location_service.dart';
import 'open_meteo.dart';

/// Stale-while-revalidate weather store.
///
/// On open: emit the cache immediately (no spinner), then fetch in the
/// background and emit again when fresh data lands. If the fetch fails the
/// cache stays on screen and [isOffline] flips true.
class WeatherController extends ChangeNotifier {
  final OpenMeteo api;
  final WeatherCache cache;
  final LocationService location;

  WeatherController({
    OpenMeteo? api,
    WeatherCache? cache,
    LocationService? location,
  })  : api = api ?? OpenMeteo(),
        cache = cache ?? WeatherCache(),
        location = location ?? LocationService(api ?? OpenMeteo());

  WeatherBundle? _bundle;
  WeatherBundle? get bundle => _bundle;

  /// Test seam: lets a widget test hand the controller a fixed bundle so a
  /// sheet can be opened without any network or GPS.
  @visibleForTesting
  set debugBundle(WeatherBundle? value) {
    _bundle = value;
    notifyListeners();
  }

  bool _isOffline = false;
  bool get isOffline => _isOffline;

  bool _isRefreshing = false;
  bool get isRefreshing => _isRefreshing;

  String? _error;
  String? get error => _error;

  SavedPlace? _place;
  SavedPlace? get place => _place;

  bool _started = false;

  /// Loads cache, then refreshes. Safe to call more than once.
  Future<void> start({SavedPlace? place}) async {
    if (_started) return;
    _started = true;

    _bundle = await cache.read();
    if (_bundle != null) notifyListeners();

    if (place != null) {
      _place = place;
      await refresh();
      return;
    }

    final result = await location.currentPlace();
    if (result.place != null) {
      _place = result.place;
      await refresh();
    } else {
      _error = result.problem;
      // If we have a cache we can still show it; otherwise the UI offers
      // a city search.
      notifyListeners();
    }
  }

  /// Points the app at a new place and refetches.
  Future<void> setPlace(SavedPlace place) async {
    _place = place;
    _error = null;
    notifyListeners();
    await refresh();
  }

  Future<void> refresh() async {
    final p = _place;
    if (p == null) return;
    if (_isRefreshing) return;
    _isRefreshing = true;
    notifyListeners();

    try {
      final fresh = await api.fetch(
        latitude: p.latitude,
        longitude: p.longitude,
        placeName: p.name,
      );
      _bundle = fresh;
      _isOffline = false;
      _error = null;
      await cache.write(fresh);
    } catch (e) {
      _isOffline = true;
      _error = e.toString();
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }
}
