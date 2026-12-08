import '../models/weather.dart';
import 'format.dart';
import 'wmo.dart';

/// Turns numbers into one plain sentence, e.g.
/// "Warm and sticky. Rain around 4pm."
class Headline {
  final String text;
  final bool harmattan;

  const Headline(this.text, {this.harmattan = false});
}

class HeadlineBuilder {
  static Headline build({
    required WeatherBundle bundle,
    required bool fahrenheit,
    required HarmattanVerdict harmattan,
  }) {
    final c = bundle.current;
    final tempC = c.temperature;
    final humidity = c.humidity;

    if (harmattan.level != HarmattanLevel.none) {
      return Headline(harmattan.headline, harmattan: true);
    }

    final feel = _feel(tempC, humidity);
    final rain = _rainPhrase(bundle);
    final sky = _skyPhrase(c.weatherCode, c.cloudCover);

    final parts = <String>[];
    parts.add(feel);
    if (sky != null) parts.add(sky);
    if (rain != null) parts.add(rain);

    return Headline(parts.join('. ') + '.');
  }

  static String _feel(double tempC, double humidity) {
    if (tempC < 3) return 'Freezing';
    if (tempC < 9) return 'Cold';
    if (tempC < 15) return 'Chilly';
    if (tempC < 20) return 'Cool';
    if (tempC < 25) return 'Mild';
    if (tempC < 29) {
      if (humidity >= 75) return 'Warm and sticky';
      if (humidity <= 35) return 'Warm and dry';
      return 'Warm';
    }
    if (tempC < 34) {
      if (humidity >= 70) return 'Hot and muggy';
      if (humidity <= 30) return 'Hot and dry';
      return 'Hot';
    }
    if (humidity >= 65) return 'Sweltering and humid';
    return 'Sweltering';
  }

  static String? _skyPhrase(int code, double cloudCover) {
    if (Wmo.isFog(code)) return 'Fog hanging about';
    if (Wmo.isRain(code) || Wmo.isSnow(code)) return null; // rain covers it
    if (Wmo.isOvercast(code) || cloudCover >= 85) return 'Grey all over';
    if (cloudCover >= 55) return 'Clouds about';
    if (cloudCover <= 15) return 'Clear skies';
    return null;
  }

  static String? _rainPhrase(WeatherBundle bundle) {
    final next = bundle.nextRain();
    if (next == null) return null;
    final local = bundle.local(next.time);
    final when = timeLabel(local);
    final heavy =
        next.precipitationMm >= 2.5 || next.precipitationProbability >= 80;
    if (Wmo.isSnow(next.weatherCode)) return 'Snow around $when';
    if (heavy) return 'Heavy rain around $when';
    return 'Rain around $when';
  }
}

// ---------------------------------------------------------------------------
// Harmattan detection
// ---------------------------------------------------------------------------

enum HarmattanLevel { none, possible, likely }

class HarmattanVerdict {
  final HarmattanLevel level;
  final int score;
  final String headline;
  final List<String> signals;

  const HarmattanVerdict({
    required this.level,
    required this.score,
    required this.headline,
    required this.signals,
  });

  static const none = HarmattanVerdict(
    level: HarmattanLevel.none,
    score: 0,
    headline: '',
    signals: [],
  );

  bool get isActive => level != HarmattanLevel.none;
}

/// The harmattan is a dry, dusty north-east trade wind off the Sahara that
/// shows up in West Africa between December and February. We look for five
/// signals and only claim it when most of them line up.
class HarmattanDetector {
  static HarmattanVerdict detect({
    required WeatherBundle bundle,
    required DateTime atUtc,
  }) {
    final local = bundle.local(atUtc);
    final hour = bundle.hourAt(atUtc);
    final air = bundle.air.at(atUtc);

    final dust = air?.dust ?? bundle.air.dust ?? 0;
    final pm10 = air?.pm10 ?? bundle.air.pm10 ?? 0;
    final humidity = hour?.humidity ?? bundle.current.humidity;
    final windDir = hour?.windDirection ?? bundle.current.windDirection;
    final windSpeed = hour?.windSpeed ?? bundle.current.windSpeed;

    var score = 0;
    final signals = <String>[];

    // 1. Dust — the defining signal. 2 points when clearly dusty.
    if (dust >= 120) {
      score += 2;
      signals.add('dust ${dust.round()} \u00b5g/m\u00b3');
    } else if (dust >= 55) {
      score += 1;
      signals.add('dust ${dust.round()} \u00b5g/m\u00b3');
    }

    // 2. PM10 — coarse particulate, the thing you can see.
    if (pm10 >= 150) {
      score += 2;
      signals.add('PM10 ${pm10.round()}');
    } else if (pm10 >= 80) {
      score += 1;
      signals.add('PM10 ${pm10.round()}');
    }

    // 3. Low humidity — harmattan air is bone dry.
    if (humidity <= 35) {
      score += 2;
      signals.add('humidity ${humidity.round()}%');
    } else if (humidity <= 55) {
      score += 1;
      signals.add('humidity ${humidity.round()}%');
    }

    // 4. Dry north-east wind.
    final ne = northEastAlignment(windDir);
    if (ne >= 0.75 && windSpeed >= 8) {
      score += 2;
      signals.add('${compassPoint(windDir)} wind');
    } else if (ne >= 0.5) {
      score += 1;
      signals.add('${compassPoint(windDir)} wind');
    }

    // 5. Season — December to February.
    if (local.month == 12 || local.month == 1 || local.month == 2) {
      score += 2;
      signals.add('in season');
    }

    // Max is 10. 7+ is a confident call, 4-6 is "possible".
    if (score >= 7) {
      return HarmattanVerdict(
        level: HarmattanLevel.likely,
        score: score,
        headline:
            'Harmattan haze. Visibility down \u2014 lip balm and a scarf.',
        signals: signals,
      );
    }
    if (score >= 4) {
      return HarmattanVerdict(
        level: HarmattanLevel.possible,
        score: score,
        headline:
            'Possible harmattan haze. Dust in the air \u2014 keep a scarf handy.',
        signals: signals,
      );
    }
    return HarmattanVerdict(
      level: HarmattanLevel.none,
      score: score,
      headline: '',
      signals: signals,
    );
  }
}
