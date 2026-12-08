import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather.dart';

/// Thin client for the two keyless Open-Meteo endpoints.
///
/// Forecast:    https://api.open-meteo.com/v1/forecast
/// Air quality: https://air-quality-api.open-meteo.com/v1/air-quality
///
/// No API key, no signup. Data is CC BY 4.0 — attribution is shown in About.
class OpenMeteo {
  static const _forecastHost = 'api.open-meteo.com';
  static const _airHost = 'air-quality-api.open-meteo.com';
  static const _geocodeHost = 'geocoding-api.open-meteo.com';

  final http.Client _client;
  OpenMeteo({http.Client? client}) : _client = client ?? http.Client();

  static const _hourlyFields = [
    'temperature_2m',
    'apparent_temperature',
    'precipitation',
    'precipitation_probability',
    'weather_code',
    'relative_humidity_2m',
    'wind_speed_10m',
    'wind_direction_10m',
    'uv_index',
    'visibility',
    'cloud_cover',
  ];

  static const _currentFields = [
    'temperature_2m',
    'relative_humidity_2m',
    'apparent_temperature',
    'is_day',
    'precipitation',
    'weather_code',
    'cloud_cover',
    'pressure_msl',
    'wind_speed_10m',
    'wind_direction_10m',
    'wind_gusts_10m',
  ];

  static const _dailyFields = [
    'weather_code',
    'temperature_2m_max',
    'temperature_2m_min',
    'sunrise',
    'sunset',
    'precipitation_probability_max',
    'uv_index_max',
    'precipitation_sum',
  ];

  /// Fetches forecast + air quality and merges them into one bundle.
  Future<WeatherBundle> fetch({
    required double latitude,
    required double longitude,
    required String placeName,
  }) async {
    final forecastUri = Uri.https(_forecastHost, '/v1/forecast', {
      'latitude': latitude.toStringAsFixed(4),
      'longitude': longitude.toStringAsFixed(4),
      'current': _currentFields.join(','),
      'hourly': _hourlyFields.join(','),
      'daily': _dailyFields.join(','),
      'timezone': 'auto',
      'forecast_days': '7',
      'wind_speed_unit': 'kmh',
    });

    final airUri = Uri.https(_airHost, '/v1/air-quality', {
      'latitude': latitude.toStringAsFixed(4),
      'longitude': longitude.toStringAsFixed(4),
      'current': 'pm10,pm2_5,dust,us_aqi',
      'hourly': 'pm10,pm2_5,dust',
      'timezone': 'auto',
      'forecast_days': '2',
    });

    // Air quality is optional: if it fails we still show the weather.
    final results = await Future.wait([
      _getJson(forecastUri),
      _getJson(airUri).catchError((_) => <String, dynamic>{}),
    ]);

    final forecast = results[0];
    final air = results[1];

    final offset = (forecast['utc_offset_seconds'] as num?)?.toInt() ?? 0;
    final tz = forecast['timezone'] as String? ?? 'UTC';

    return WeatherBundle(
      current: _parseCurrent(forecast, offset),
      hourly: _parseHourly(forecast, offset),
      daily: _parseDaily(forecast, offset),
      air: _parseAir(air, offset),
      utcOffsetSeconds: offset,
      timezone: tz,
      placeName: placeName,
      latitude: latitude,
      longitude: longitude,
      fetchedAt: DateTime.now().toUtc(),
    );
  }

  /// City search fallback. Returns up to [count] matches.
  Future<List<Place>> searchPlaces(String query, {int count = 6}) async {
    if (query.trim().length < 2) return const [];
    final uri = Uri.https(_geocodeHost, '/v1/search', {
      'name': query.trim(),
      'count': '$count',
      'language': 'en',
      'format': 'json',
    });
    final json = await _getJson(uri);
    final list = (json['results'] as List?) ?? const [];
    return list.map((e) {
      final m = e as Map<String, dynamic>;
      final admin = m['admin1'] as String?;
      final country = m['country'] as String?;
      final parts = [admin, country].whereType<String>().toList();
      return Place(
        name: m['name'] as String? ?? 'Unknown',
        latitude: (m['latitude'] as num).toDouble(),
        longitude: (m['longitude'] as num).toDouble(),
        subtitle: parts.join(', '),
      );
    }).toList();
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final res = await _client
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw OpenMeteoException(
        'Open-Meteo returned ${res.statusCode} for ${uri.path}',
      );
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) {
      throw const OpenMeteoException('Unexpected response shape');
    }
    return decoded;
  }

  // ---- parsing helpers -------------------------------------------------

  static DateTime _t(String s, int offset) {
    // Open-Meteo gives wall-clock strings for the location, e.g.
    // "2026-12-08T14:00". Treat as UTC then subtract the offset to get the
    // real instant.
    final naive = DateTime.parse('${s}Z');
    return naive.subtract(Duration(seconds: offset));
  }

  static List<double?> _arr(Map<String, dynamic>? m, String key) {
    final v = m?[key];
    if (v is! List) return const [];
    return v.map((e) => e is num ? e.toDouble() : null).toList();
  }

  static List<String> _strArr(Map<String, dynamic>? m, String key) {
    final v = m?[key];
    if (v is! List) return const [];
    return v.map((e) => e?.toString() ?? '').toList();
  }

  static double _at(List<double?> l, int i, [double fallback = 0]) {
    if (i < 0 || i >= l.length) return fallback;
    return l[i] ?? fallback;
  }

  static CurrentWeather _parseCurrent(Map<String, dynamic> j, int offset) {
    final c = j['current'] as Map<String, dynamic>? ?? const {};
    double d(String k) => (c[k] as num?)?.toDouble() ?? 0;
    return CurrentWeather(
      time: _t(c['time'] as String? ?? '1970-01-01T00:00', offset),
      temperature: d('temperature_2m'),
      apparentTemperature: d('apparent_temperature'),
      humidity: d('relative_humidity_2m'),
      precipitationMm: d('precipitation'),
      weatherCode: (c['weather_code'] as num?)?.toInt() ?? 0,
      cloudCover: d('cloud_cover'),
      pressureHpa: d('pressure_msl'),
      windSpeed: d('wind_speed_10m'),
      windDirection: d('wind_direction_10m'),
      windGusts: d('wind_gusts_10m'),
      isDay: (c['is_day'] as num?)?.toInt() == 1,
    );
  }

  static List<HourlyPoint> _parseHourly(Map<String, dynamic> j, int offset) {
    final h = j['hourly'] as Map<String, dynamic>?;
    final times = _strArr(h, 'time');
    final temp = _arr(h, 'temperature_2m');
    final app = _arr(h, 'apparent_temperature');
    final mm = _arr(h, 'precipitation');
    final pp = _arr(h, 'precipitation_probability');
    final code = _arr(h, 'weather_code');
    final hum = _arr(h, 'relative_humidity_2m');
    final ws = _arr(h, 'wind_speed_10m');
    final wd = _arr(h, 'wind_direction_10m');
    final uv = _arr(h, 'uv_index');
    final vis = _arr(h, 'visibility');
    final cc = _arr(h, 'cloud_cover');

    final out = <HourlyPoint>[];
    for (var i = 0; i < times.length; i++) {
      if (times[i].isEmpty) continue;
      out.add(HourlyPoint(
        time: _t(times[i], offset),
        temperature: _at(temp, i),
        apparentTemperature: _at(app, i),
        precipitationMm: _at(mm, i),
        precipitationProbability: _at(pp, i),
        weatherCode: _at(code, i).round(),
        humidity: _at(hum, i),
        windSpeed: _at(ws, i),
        windDirection: _at(wd, i),
        uvIndex: _at(uv, i),
        visibilityM: _at(vis, i, 24000),
        cloudCover: _at(cc, i),
      ));
    }
    return out;
  }

  static List<DailyPoint> _parseDaily(Map<String, dynamic> j, int offset) {
    final d = j['daily'] as Map<String, dynamic>?;
    final dates = _strArr(d, 'time');
    final code = _arr(d, 'weather_code');
    final max = _arr(d, 'temperature_2m_max');
    final min = _arr(d, 'temperature_2m_min');
    final sr = _strArr(d, 'sunrise');
    final ss = _strArr(d, 'sunset');
    final pp = _arr(d, 'precipitation_probability_max');
    final uv = _arr(d, 'uv_index_max');
    final sum = _arr(d, 'precipitation_sum');

    final out = <DailyPoint>[];
    for (var i = 0; i < dates.length; i++) {
      if (dates[i].isEmpty) continue;
      final sunrise = i < sr.length && sr[i].isNotEmpty
          ? _t(sr[i], offset)
          : _t('${dates[i]}T06:00', offset);
      final sunset = i < ss.length && ss[i].isNotEmpty
          ? _t(ss[i], offset)
          : _t('${dates[i]}T18:00', offset);
      out.add(DailyPoint(
        date: _t('${dates[i]}T00:00', offset),
        weatherCode: _at(code, i).round(),
        tempMax: _at(max, i),
        tempMin: _at(min, i),
        sunrise: sunrise,
        sunset: sunset,
        precipitationProbabilityMax: _at(pp, i),
        uvIndexMax: _at(uv, i),
        precipitationSum: _at(sum, i),
      ));
    }
    return out;
  }

  static AirQuality _parseAir(Map<String, dynamic> j, int offset) {
    if (j.isEmpty) return AirQuality.empty;
    final c = j['current'] as Map<String, dynamic>? ?? const {};
    final h = j['hourly'] as Map<String, dynamic>?;
    final times = _strArr(h, 'time');
    final pm10 = _arr(h, 'pm10');
    final pm25 = _arr(h, 'pm2_5');
    final dust = _arr(h, 'dust');

    final hourly = <AirPoint>[];
    for (var i = 0; i < times.length; i++) {
      if (times[i].isEmpty) continue;
      hourly.add(AirPoint(
        time: _t(times[i], offset),
        pm10: i < pm10.length ? pm10[i] : null,
        pm25: i < pm25.length ? pm25[i] : null,
        dust: i < dust.length ? dust[i] : null,
      ));
    }

    return AirQuality(
      pm10: (c['pm10'] as num?)?.toDouble(),
      pm25: (c['pm2_5'] as num?)?.toDouble(),
      dust: (c['dust'] as num?)?.toDouble(),
      usAqi: (c['us_aqi'] as num?)?.toDouble(),
      hourly: hourly,
    );
  }
}

class Place {
  final String name;
  final String subtitle;
  final double latitude;
  final double longitude;

  const Place({
    required this.name,
    required this.subtitle,
    required this.latitude,
    required this.longitude,
  });
}

class OpenMeteoException implements Exception {
  final String message;
  const OpenMeteoException(this.message);
  @override
  String toString() => message;
}
