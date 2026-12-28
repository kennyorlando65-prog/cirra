import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather.dart';

/// NASA EONET (Earth Observatory Natural Event Tracker) — keyless.
///
/// Returns nearby natural events (dust storms, wildfires, severe storms,
/// volcanoes) within [radiusKm] of the observer. Used to surface a quiet
/// note in the Air sheet about things that affect the sky/air.
///
/// https://eonet.gsfc.nasa.gov/documentation
class EonetClient {
  static const _host = 'eonet.gsfc.nasa.gov';

  final http.Client _client;
  EonetClient({http.Client? client}) : _client = client ?? http.Client();

  /// Events within [radiusKm] km of [latitude]/[longitude] from the last [days] days.
  Future<List<EonetEvent>> nearby({
    required double latitude,
    required double longitude,
    required double radiusKm,
    int days = 7,
  }) async {
    final now = DateTime.now().toUtc();
    final start = now.subtract(Duration(days: days));
    final uri = Uri.https(_host, '/api/v3/events', {
      'lat': latitude.toStringAsFixed(4),
      'lon': longitude.toStringAsFixed(4),
      'radius': radiusKm.toStringAsFixed(0),
      'start': start.toIso8601String(),
      'status': 'open',
      'limit': '20',
    });

    try {
      final res = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return const [];
      final j = jsonDecode(res.body);
      if (j is! Map<String, dynamic>) return const [];
      final events = (j['events'] as List?) ?? const [];
      return events
          .map((e) => _parseEvent(e as Map<String, dynamic>))
          .whereType<EonetEvent>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  EonetEvent _parseEvent(Map<String, dynamic> j) {
    final geometries = (j['geometries'] as List?) ?? const [];
    final latest = geometries.isNotEmpty
        ? geometries.last as Map<String, dynamic>
        : <String, dynamic>{};
    final dateStr = latest['date'] as String?;
    final coords = latest['coordinates'] as List?;
    final lat = coords != null && coords.length > 1 && coords[1] is num
        ? coords[1].toDouble()
        : 0.0;
    final lon = coords != null && coords.length > 0 && coords[0] is num
        ? coords[0].toDouble()
        : 0.0;
    return EonetEvent(
      title: (j['title'] as String?) ?? 'Untitled event',
      category: _category(j),
      date: dateStr != null ? DateTime.tryParse(dateStr) : null,
      latitude: lat,
      longitude: lon,
    );
  }

  String _category(Map<String, dynamic> j) {
    final cats = (j['categories'] as List?) ?? const [];
    if (cats.isNotEmpty) {
      final c = cats.first as Map<String, dynamic>?;
      return c?['title'] as String? ?? 'Event';
    }
    return 'Event';
  }
}

/// One nearby natural event.
class EonetEvent {
  final String title;
  final String category;
  final DateTime? date;
  final double latitude;
  final double longitude;
  const EonetEvent({
    required this.title, required this.category, this.date,
    required this.latitude, required this.longitude,
  });
}

/// NASA DONKI — keyless space-weather notifications (CMEs, flares, G-storms).
/// https://api.donki.nasa.gov
class DonkiClient {
  static const _host = 'api.donki.nasa.gov';

  final http.Client _client;
  DonkiClient({http.Client? client}) : _client = client ?? http.Client();

  /// Latest notifications within [days] days.
  Future<List<DonkiNotification>> recent({int days = 7}) async {
    final start = DateTime.now().toUtc().subtract(Duration(days: days));
    final end = DateTime.now().toUtc();
    final uri = Uri.https(_host, '/DKI/notifications', {
      'startDate': _date(start),
      'endDate': _date(end),
    });

    try {
      final res = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return const [];
      final j = jsonDecode(res.body);
      if (j is! List) return const [];
      return j
          .map((e) => _parseNotification(e as Map<String, dynamic>))
          .whereType<DonkiNotification>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  DonkiNotification _parseNotification(Map<String, dynamic> j) {
    return DonkiNotification(
      title: (j['title'] as String?) ?? 'Space weather event',
      type: (j['type'] as String?) ?? 'notification',
      activityId: (j['activityID'] as num?)?.toInt(),
      link: (j['link'] as String?) ?? '',
    );
  }
}

/// One space-weather notification.
class DonkiNotification {
  final String title;
  final String type;
  final int? activityId;
  final String link;
  const DonkiNotification({
    required this.title, required this.type, this.activityId, required this.link,
  });
}

/// A small note derived from NASA data that the Sky sheet can show.
class NasaNote {
  final String text;
  final int color;
  const NasaNote({required this.text, required this.color});
}
