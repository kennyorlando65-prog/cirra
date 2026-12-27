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

  /// Called after a successful fetch so the home-screen widget can be updated
  /// with the newest numbers. Injected so tests stay hermetic.
  Future<void> Function(WeatherBundle bundle)? onBundleUpdated;

  WeatherController({
    OpenMeteo? api,
    WeatherCache? cache,
    LocationService? location,
    this.onBundleUpdated,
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

  /// How old data may be before a resume bothers to refetch.
  static const Duration staleAfter = Duration(minutes: 15);

  /// Monotonic id for the newest in-flight request.
  ///
  /// Switching city while a fetch is in flight used to be a silent data bug:
  /// [refresh] returned early when [_isRefreshing] was true, so the new city's
  /// fetch was dropped, and the old response then overwrote the bundle and the
  /// cache with the *previous* city's weather. Every request now carries an id
  /// and a response is only allowed to land if it is still the newest one.
  int _requestId = 0;

  /// Loads cache, then refreshes. Safe to call more than once.
  Future<void> start({SavedPlace? place}) async {
    if (_started) return;
    _started = true;

    final startRequestId = _requestId;
    final cached = await cache.read();
    if (_bundle == null && cached != null) {
      _bundle = cached;
      notifyListeners();
    }

    // A manual setPlace() won while reading the cache.
    if (_requestId != startRequestId || _place != null) return;

    if (place != null) {
      _place = place;
      await refresh();
      return;
    }

    final result = await location.currentPlace();
    // A manual setPlace() won while waiting for GPS.
    if (_requestId != startRequestId || _place != null) return;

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

  /// Refetches only when the data on screen is older than [staleAfter].
  /// Used on resume so a quick app switch does not hammer the API.
  Future<void> refreshIfStale() async {
    final b = _bundle;
    if (b == null) {
      await refresh();
      return;
    }
    final age = DateTime.now().toUtc().difference(b.fetchedAt);
    if (age >= staleAfter) await refresh();
  }

  Future<void> refresh() async {
    final p = _place;
    if (p == null) return;

    // Claim this request. Any response that is not the newest one is dropped.
    final id = ++_requestId;
    _isRefreshing = true;
    notifyListeners();

    try {
      final fresh = await api.fetch(
        latitude: p.latitude,
        longitude: p.longitude,
        placeName: p.name,
      );
      // A newer city was picked while this was in flight: discard it, and do
      // not touch the bundle or the cache.
      if (id != _requestId) return;
      _bundle = fresh;
      _isOffline = false;
      _error = null;
      await cache.write(fresh);
      // Only the winning request may push to the home-screen widget.
      if (id == _requestId) {
        try {
          await onBundleUpdated?.call(fresh);
        } catch (_) {
          // A widget failure must never break the app.
        }
      }
    } catch (e) {
      if (id != _requestId) return;
      _isOffline = true;
      _error = e.toString();
    } finally {
      // Only the newest request owns the spinner. A superseded one must not
      // clear the flag the newer request is still using.
      if (id == _requestId) {
        _isRefreshing = false;
        notifyListeners();
      }
    }
  }
}
