import 'dart:math' as math;

/// All times in this file are stored as **UTC instants**.
/// Open-Meteo returns wall-clock strings for the location's timezone, so we
/// convert on parse using the response's `utc_offset_seconds`. Display code
/// converts back with [WeatherBundle.local].

class CurrentWeather {
  final DateTime time;
  final double temperature;
  final double apparentTemperature;
  final double humidity;
  final double precipitationMm;
  final int weatherCode;
  final double cloudCover;
  final double pressureHpa;
  final double windSpeed;
  final double windDirection;
  final double windGusts;
  final bool isDay;

  const CurrentWeather({
    required this.time,
    required this.temperature,
    required this.apparentTemperature,
    required this.humidity,
    required this.precipitationMm,
    required this.weatherCode,
    required this.cloudCover,
    required this.pressureHpa,
    required this.windSpeed,
    required this.windDirection,
    required this.windGusts,
    required this.isDay,
  });
}

class HourlyPoint {
  final DateTime time;
  final double temperature;
  final double apparentTemperature;
  final double precipitationMm;
  final double precipitationProbability;
  final int weatherCode;
  final double humidity;
  final double windSpeed;
  final double windDirection;
  final double uvIndex;
  final double visibilityM;
  final double cloudCover;

  const HourlyPoint({
    required this.time,
    required this.temperature,
    required this.apparentTemperature,
    required this.precipitationMm,
    required this.precipitationProbability,
    required this.weatherCode,
    required this.humidity,
    required this.windSpeed,
    required this.windDirection,
    required this.uvIndex,
    required this.visibilityM,
    required this.cloudCover,
  });
}

class DailyPoint {
  final DateTime date;
  final int weatherCode;
  final double tempMax;
  final double tempMin;
  final DateTime sunrise;
  final DateTime sunset;
  final double precipitationProbabilityMax;
  final double uvIndexMax;
  final double precipitationSum;

  const DailyPoint({
    required this.date,
    required this.weatherCode,
    required this.tempMax,
    required this.tempMin,
    required this.sunrise,
    required this.sunset,
    required this.precipitationProbabilityMax,
    required this.uvIndexMax,
    required this.precipitationSum,
  });
}

class AirPoint {
  final DateTime time;
  final double? pm10;
  final double? pm25;
  final double? dust;

  const AirPoint({required this.time, this.pm10, this.pm25, this.dust});
}

class AirQuality {
  final double? pm10;
  final double? pm25;
  final double? dust;
  final double? usAqi;
  final List<AirPoint> hourly;

  const AirQuality({
    this.pm10,
    this.pm25,
    this.dust,
    this.usAqi,
    this.hourly = const [],
  });

  static const empty = AirQuality();

  /// Nearest hourly air sample to [t], or null when the air API had no data.
  AirPoint? at(DateTime t) {
    if (hourly.isEmpty) return null;
    AirPoint best = hourly.first;
    var bestDelta = (best.time.difference(t)).inSeconds.abs();
    for (final p in hourly) {
      final d = p.time.difference(t).inSeconds.abs();
      if (d < bestDelta) {
        bestDelta = d;
        best = p;
      }
    }
    return best;
  }
}

class WeatherBundle {
  final CurrentWeather current;
  final List<HourlyPoint> hourly;
  final List<DailyPoint> daily;
  final AirQuality air;
  final int utcOffsetSeconds;
  final String timezone;
  final String placeName;
  final double latitude;
  final double longitude;
  final DateTime fetchedAt;

  const WeatherBundle({
    required this.current,
    required this.hourly,
    required this.daily,
    required this.air,
    required this.utcOffsetSeconds,
    required this.timezone,
    required this.placeName,
    required this.latitude,
    required this.longitude,
    required this.fetchedAt,
  });

  /// Converts a UTC instant into the location's wall-clock time.
  DateTime local(DateTime utc) =>
      utc.add(Duration(seconds: utcOffsetSeconds));

  /// The location's wall-clock "now".
  DateTime get localNow => local(DateTime.now().toUtc());

  /// Hourly points from the current hour forward, capped at [count].
  List<HourlyPoint> upcomingHours({int count = 24}) {
    final now = DateTime.now().toUtc();
    final start = now.subtract(const Duration(minutes: 30));
    final out = hourly.where((h) => h.time.isAfter(start)).take(count).toList();
    if (out.isNotEmpty) return out;
    return hourly.take(count).toList();
  }

  /// The hourly point closest to [t].
  HourlyPoint? hourAt(DateTime t) {
    if (hourly.isEmpty) return null;
    HourlyPoint best = hourly.first;
    var bestDelta = best.time.difference(t).inSeconds.abs();
    for (final h in hourly) {
      final d = h.time.difference(t).inSeconds.abs();
      if (d < bestDelta) {
        bestDelta = d;
        best = h;
      }
    }
    return best;
  }

  /// Today's daily point (falls back to the first available day).
  DailyPoint get today {
    final nowLocal = localNow;
    for (final d in daily) {
      final dl = local(d.date);
      if (dl.year == nowLocal.year &&
          dl.month == nowLocal.month &&
          dl.day == nowLocal.day) {
        return d;
      }
    }
    return daily.first;
  }

  /// Sunrise/sunset for the day containing [t] (location-local).
  ({DateTime sunrise, DateTime sunset})? sunTimesFor(DateTime t) {
    final tl = local(t);
    for (final d in daily) {
      final dl = local(d.date);
      if (dl.year == tl.year && dl.month == tl.month && dl.day == tl.day) {
        return (sunrise: d.sunrise, sunset: d.sunset);
      }
    }
    if (daily.isEmpty) return null;
    return (sunrise: daily.first.sunrise, sunset: daily.first.sunset);
  }

  /// Next sunrise after [t] — used to bound the moon's night arc.
  DateTime? nextSunriseAfter(DateTime t) {
    for (final d in daily) {
      if (d.sunrise.isAfter(t)) return d.sunrise;
    }
    return null;
  }

  /// The next hour (within [withinHours]) where rain is likely, if any.
  HourlyPoint? nextRain({int withinHours = 12}) {
    final now = DateTime.now().toUtc();
    for (final h in hourly) {
      if (h.time.isBefore(now)) continue;
      if (h.time.difference(now).inHours > withinHours) break;
      if (h.precipitationProbability >= 50 || h.precipitationMm >= 0.4) {
        return h;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'current': {
          'time': current.time.toIso8601String(),
          'temperature': current.temperature,
          'apparent': current.apparentTemperature,
          'humidity': current.humidity,
          'precip': current.precipitationMm,
          'code': current.weatherCode,
          'cloud': current.cloudCover,
          'pressure': current.pressureHpa,
          'wind': current.windSpeed,
          'windDir': current.windDirection,
          'gusts': current.windGusts,
          'isDay': current.isDay,
        },
        'hourly': hourly
            .map((h) => {
                  't': h.time.toIso8601String(),
                  'temp': h.temperature,
                  'app': h.apparentTemperature,
                  'mm': h.precipitationMm,
                  'pp': h.precipitationProbability,
                  'code': h.weatherCode,
                  'hum': h.humidity,
                  'ws': h.windSpeed,
                  'wd': h.windDirection,
                  'uv': h.uvIndex,
                  'vis': h.visibilityM,
                  'cc': h.cloudCover,
                })
            .toList(),
        'daily': daily
            .map((d) => {
                  'date': d.date.toIso8601String(),
                  'code': d.weatherCode,
                  'max': d.tempMax,
                  'min': d.tempMin,
                  'sr': d.sunrise.toIso8601String(),
                  'ss': d.sunset.toIso8601String(),
                  'pp': d.precipitationProbabilityMax,
                  'uv': d.uvIndexMax,
                  'sum': d.precipitationSum,
                })
            .toList(),
        'air': {
          'pm10': air.pm10,
          'pm25': air.pm25,
          'dust': air.dust,
          'aqi': air.usAqi,
          'hourly': air.hourly
              .map((a) => {
                    't': a.time.toIso8601String(),
                    'pm10': a.pm10,
                    'pm25': a.pm25,
                    'dust': a.dust,
                  })
              .toList(),
        },
        'offset': utcOffsetSeconds,
        'tz': timezone,
        'place': placeName,
        'lat': latitude,
        'lon': longitude,
        'fetchedAt': fetchedAt.toIso8601String(),
      };

  static WeatherBundle fromJson(Map<String, dynamic> j) {
    double d(dynamic v) => v is num ? v.toDouble() : 0.0;
    double? dn(dynamic v) => v is num ? v.toDouble() : null;
    DateTime t(dynamic v) => DateTime.parse(v as String).toUtc();

    final c = j['current'] as Map<String, dynamic>;
    return WeatherBundle(
      current: CurrentWeather(
        time: t(c['time']),
        temperature: d(c['temperature']),
        apparentTemperature: d(c['apparent']),
        humidity: d(c['humidity']),
        precipitationMm: d(c['precip']),
        weatherCode: (c['code'] as num?)?.toInt() ?? 0,
        cloudCover: d(c['cloud']),
        pressureHpa: d(c['pressure']),
        windSpeed: d(c['wind']),
        windDirection: d(c['windDir']),
        windGusts: d(c['gusts']),
        isDay: c['isDay'] as bool? ?? true,
      ),
      hourly: (j['hourly'] as List)
          .map((e) => e as Map<String, dynamic>)
          .map((h) => HourlyPoint(
                time: t(h['t']),
                temperature: d(h['temp']),
                apparentTemperature: d(h['app']),
                precipitationMm: d(h['mm']),
                precipitationProbability: d(h['pp']),
                weatherCode: (h['code'] as num?)?.toInt() ?? 0,
                humidity: d(h['hum']),
                windSpeed: d(h['ws']),
                windDirection: d(h['wd']),
                uvIndex: d(h['uv']),
                visibilityM: d(h['vis']),
                cloudCover: d(h['cc']),
              ))
          .toList(),
      daily: (j['daily'] as List)
          .map((e) => e as Map<String, dynamic>)
          .map((x) => DailyPoint(
                date: t(x['date']),
                weatherCode: (x['code'] as num?)?.toInt() ?? 0,
                tempMax: d(x['max']),
                tempMin: d(x['min']),
                sunrise: t(x['sr']),
                sunset: t(x['ss']),
                precipitationProbabilityMax: d(x['pp']),
                uvIndexMax: d(x['uv']),
                precipitationSum: d(x['sum']),
              ))
          .toList(),
      air: () {
        final a = j['air'] as Map<String, dynamic>? ?? const {};
        return AirQuality(
          pm10: dn(a['pm10']),
          pm25: dn(a['pm25']),
          dust: dn(a['dust']),
          usAqi: dn(a['aqi']),
          hourly: ((a['hourly'] as List?) ?? const [])
              .map((e) => e as Map<String, dynamic>)
              .map((x) => AirPoint(
                    time: t(x['t']),
                    pm10: dn(x['pm10']),
                    pm25: dn(x['pm25']),
                    dust: dn(x['dust']),
                  ))
              .toList(),
        );
      }(),
      utcOffsetSeconds: (j['offset'] as num?)?.toInt() ?? 0,
      timezone: j['tz'] as String? ?? 'UTC',
      placeName: j['place'] as String? ?? 'Unknown',
      latitude: d(j['lat']),
      longitude: d(j['lon']),
      fetchedAt: t(j['fetchedAt']),
    );
  }
}

/// Small helper used by the atmosphere engine.
double clamp01(double v) => v.clamp(0.0, 1.0);

/// Linear interpolation between two doubles.
double lerpD(double a, double b, double t) => a + (b - a) * t;

/// Smoothstep easing.
double smoothstep(double t) {
  final x = clamp01(t);
  return x * x * (3 - 2 * x);
}

/// Distance in degrees between two compass bearings.
double bearingDelta(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

/// Compass point for a bearing in degrees.
String compassPoint(double deg) {
  const names = [
    'N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE',
    'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW',
  ];
  final i = (((deg % 360) / 22.5).round()) % 16;
  return names[i];
}

/// True when [deg] points roughly north-east (the harmattan's source).
double northEastAlignment(double deg) {
  // 45° is NE. 1.0 at NE, 0.0 at 90° away.
  return clamp01(1 - bearingDelta(deg, 45) / 90);
}

/// Convenience: the hour of day as a fraction 0..1.
double dayFraction(DateTime local) =>
    (local.hour * 60 + local.minute) / 1440.0;

/// Angle in radians for a sun/moon arc position.
double arcAngle(double progress) => math.pi * clamp01(progress);
