import 'package:cirra/data/repository.dart';
import 'package:cirra/main.dart';
import 'package:cirra/models/weather.dart';
import 'package:cirra/state.dart';
import 'package:cirra/theme.dart';
import 'package:cirra/util/format.dart';
import 'package:cirra/util/headline.dart';
import 'package:cirra/util/wmo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('format', () {
    test('hourLabel uses a 12-hour clock', () {
      expect(hourLabel(DateTime(2026, 12, 8, 0)), '12am');
      expect(hourLabel(DateTime(2026, 12, 8, 9)), '9am');
      expect(hourLabel(DateTime(2026, 12, 8, 12)), '12pm');
      expect(hourLabel(DateTime(2026, 12, 8, 16)), '4pm');
    });

    test('timeLabel includes minutes when present', () {
      expect(timeLabel(DateTime(2026, 12, 8, 16, 0)), '4pm');
      expect(timeLabel(DateTime(2026, 12, 8, 16, 20)), '4:20pm');
    });

    test('degrees converts to fahrenheit', () {
      expect(degrees(0, fahrenheit: false), '0\u00b0');
      expect(degrees(0, fahrenheit: true), '32\u00b0');
      expect(degrees(100, fahrenheit: true), '212\u00b0');
    });

    test('visibilityLabel switches units', () {
      expect(visibilityLabel(24000), '24 km');
      expect(visibilityLabel(1500), '1.5 km');
      expect(visibilityLabel(400), '400 m');
    });

    test('windDirLabel maps bearings to compass points', () {
      expect(windDirLabel(0), 'N');
      expect(windDirLabel(45), 'NE');
      expect(windDirLabel(180), 'S');
      expect(windDirLabel(270), 'W');
    });
  });

  group('wmo', () {
    test('classifies precipitation', () {
      expect(Wmo.isRain(61), isTrue);
      expect(Wmo.isRain(0), isFalse);
      expect(Wmo.isSnow(71), isTrue);
      expect(Wmo.isFog(45), isTrue);
      expect(Wmo.isOvercast(3), isTrue);
    });

    test('severity rises with the code', () {
      expect(Wmo.severity(51), lessThan(Wmo.severity(63)));
      expect(Wmo.severity(63), lessThan(Wmo.severity(65)));
    });
  });

  group('harmattan detection', () {
    test('none when nothing lines up', () {
      final v = HarmattanDetector.detect(
        bundle: _bundle(
          dust: 5,
          pm10: 12,
          humidity: 88,
          windDir: 250,
          windSpeed: 6,
          month: 7,
        ),
        atUtc: DateTime.utc(2026, 7, 15, 12),
      );
      expect(v.level, HarmattanLevel.none);
      expect(v.isActive, isFalse);
    });

    test('likely when every signal lines up', () {
      final v = HarmattanDetector.detect(
        bundle: _bundle(
          dust: 300,
          pm10: 400,
          humidity: 18,
          windDir: 45,
          windSpeed: 20,
          month: 1,
        ),
        atUtc: DateTime.utc(2026, 1, 15, 12),
      );
      expect(v.level, HarmattanLevel.likely);
      expect(v.headline, contains('Harmattan haze'));
      expect(v.headline, isNot(contains('Possible')));
    });

    test('possible when only some signals line up', () {
      // Dust, PM10, humidity and a NE wind, but out of season.
      final v = HarmattanDetector.detect(
        bundle: _bundle(
          dust: 60,
          pm10: 90,
          humidity: 50,
          windDir: 45,
          windSpeed: 10,
          month: 6,
        ),
        atUtc: DateTime.utc(2026, 6, 15, 12),
      );
      expect(v.level, HarmattanLevel.possible);
      expect(v.headline, contains('Possible harmattan'));
    });

    test('out of season weakens the verdict', () {
      // Identical conditions, only the month differs.
      final inSeason = HarmattanDetector.detect(
        bundle: _bundle(
          dust: 60,
          pm10: 90,
          humidity: 50,
          windDir: 45,
          windSpeed: 10,
          month: 1,
        ),
        atUtc: DateTime.utc(2026, 1, 15, 12),
      );
      final outOfSeason = HarmattanDetector.detect(
        bundle: _bundle(
          dust: 60,
          pm10: 90,
          humidity: 50,
          windDir: 45,
          windSpeed: 10,
          month: 6,
        ),
        atUtc: DateTime.utc(2026, 6, 15, 12),
      );
      expect(inSeason.score, greaterThan(outOfSeason.score));
      expect(inSeason.level, HarmattanLevel.likely);
      expect(outOfSeason.level, HarmattanLevel.possible);
    });
  });

  group('headline', () {
    test('reads as a plain sentence', () {
      final b = _bundle(
        dust: 5,
        pm10: 10,
        humidity: 80,
        windDir: 200,
        windSpeed: 8,
        month: 7,
        temp: 27,
        code: 2,
        cloud: 40,
      );
      final h = HeadlineBuilder.build(
        bundle: b,
        fahrenheit: false,
        harmattan: HarmattanVerdict.none,
      );
      expect(h.text, endsWith('.'));
      expect(h.text, contains('Warm and sticky'));
    });
  });

  group('bundle helpers', () {
    test('local() applies the utc offset', () {
      final b = _bundle(
        dust: 0,
        pm10: 0,
        humidity: 50,
        windDir: 0,
        windSpeed: 0,
        month: 1,
        offset: 3600,
      );
      final utc = DateTime.utc(2026, 1, 1, 12);
      expect(b.local(utc).hour, 13);
    });

    test('hourAt picks the nearest hour', () {
      final b = _bundle(
        dust: 0,
        pm10: 0,
        humidity: 50,
        windDir: 0,
        windSpeed: 0,
        month: 1,
      );
      final h = b.hourAt(DateTime.utc(2026, 1, 15, 12, 10));
      expect(h, isNotNull);
      expect(h!.time.hour, 12);
    });
  });

  // This class of test is what catches a missing launcher icon: resolving the
  // app icon is a real resource lookup, and it fails loudly if none exists.
  group('app shell', () {
    testWidgets('renders the empty state without crashing', (tester) async {
      final state = AppState(
        weather: _OfflineController(),
        fahrenheit: false,
      );
      await tester.pumpWidget(CirraApp(state: state));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.byType(MaterialApp), findsOneWidget);
    });

    testWidgets('lays out at two phone sizes', (tester) async {
      for (final size in [const Size(360, 800), const Size(412, 915)]) {
        await tester.binding.setSurfaceSize(size);
        final state = AppState(
          weather: _OfflineController(),
          fahrenheit: false,
        );
        await tester.pumpWidget(CirraApp(state: state));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.takeException(),
          isNull,
          reason: 'app failed to lay out at $size',
        );
      }
      await tester.binding.setSurfaceSize(null);
    });

    test('theme resolves the navy field', () {
      final theme = CirraTheme.build();
      expect(theme.scaffoldBackgroundColor, CirraTheme.bg);
      expect(theme.colorScheme.primary, CirraTheme.accent);
    });

    // Regression: opening a sheet used to throw because jumpToPage ran before
    // the PageView was mounted ("PageController has no clients"), so every
    // dock icon appeared to do nothing. This walks all four.
    testWidgets('every dock icon opens its sheet', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      final state = AppState(
        weather: _SeededController(_bundle(
          dust: 20,
          pm10: 30,
          humidity: 70,
          windDir: 200,
          windSpeed: 9,
          month: 12,
        )),
        fahrenheit: false,
      );
      await tester.pumpWidget(CirraApp(state: state));
      await tester.pump(const Duration(milliseconds: 200));

      for (final label in ['Hourly', 'Forecast', 'Air', 'Details']) {
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        expect(
          tester.takeException(),
          isNull,
          reason: 'tapping $label threw',
        );
      }
      await tester.binding.setSurfaceSize(null);
    });

    // Regression: a long headline used to push the dock off the bottom.
    testWidgets('dock stays on screen with a long headline', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      final state = AppState(
        weather: _SeededController(_bundle(
          dust: 300,
          pm10: 400,
          humidity: 18,
          windDir: 45,
          windSpeed: 20,
          month: 1,
        )),
        fahrenheit: false,
      );
      await tester.pumpWidget(CirraApp(state: state));
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      final dock = tester.getRect(find.text('Hourly'));
      expect(dock.bottom, lessThanOrEqualTo(640));
      await tester.binding.setSurfaceSize(null);
    });
  });
}

/// A controller that hands back a fixed bundle, so a sheet can be opened in a
/// test without any network or GPS.
class _SeededController extends WeatherController {
  _SeededController(this._seed);

  final WeatherBundle _seed;

  @override
  Future<void> start({place}) async {
    debugBundle = _seed;
  }
}

/// A controller that never touches the network, so widget tests are hermetic.
class _OfflineController extends WeatherController {
  @override
  Future<void> start({place}) async {
    // Deliberately does nothing: no GPS, no HTTP, no cache.
  }
}

/// Builds a real [WeatherBundle] with the fields the detector reads.
WeatherBundle _bundle({
  required double dust,
  required double pm10,
  required double humidity,
  required double windDir,
  required double windSpeed,
  required int month,
  double temp = 30,
  int code = 0,
  double cloud = 10,
  int offset = 0,
}) {
  final base = DateTime.utc(2026, month, 15, 0);

  final hourly = List.generate(48, (i) {
    final t = base.add(Duration(hours: i));
    return HourlyPoint(
      time: t,
      temperature: temp,
      apparentTemperature: temp,
      precipitationMm: 0,
      precipitationProbability: 0,
      weatherCode: code,
      humidity: humidity,
      windSpeed: windSpeed,
      windDirection: windDir,
      uvIndex: 5,
      visibilityM: 20000,
      cloudCover: cloud,
    );
  });

  final airHourly = List.generate(48, (i) {
    final t = base.add(Duration(hours: i));
    return AirPoint(time: t, pm10: pm10, pm25: pm10 * 0.4, dust: dust);
  });

  return WeatherBundle(
    current: CurrentWeather(
      time: base,
      temperature: temp,
      apparentTemperature: temp,
      humidity: humidity,
      precipitationMm: 0,
      weatherCode: code,
      cloudCover: cloud,
      pressureHpa: 1012,
      windSpeed: windSpeed,
      windDirection: windDir,
      windGusts: windSpeed * 1.4,
      isDay: true,
    ),
    hourly: hourly,
    daily: List.generate(7, (i) {
      final d = base.add(Duration(days: i));
      return DailyPoint(
        date: d,
        weatherCode: code,
        tempMax: temp + 4,
        tempMin: temp - 4,
        sunrise: d.add(const Duration(hours: 6)),
        sunset: d.add(const Duration(hours: 18)),
        precipitationProbabilityMax: 0,
        uvIndexMax: 6,
        precipitationSum: 0,
      );
    }),
    air: AirQuality(
      pm10: pm10,
      pm25: pm10 * 0.4,
      dust: dust,
      usAqi: 40,
      hourly: airHourly,
    ),
    utcOffsetSeconds: offset,
    timezone: 'UTC',
    placeName: 'Test',
    latitude: 6.5,
    longitude: 3.4,
    fetchedAt: base,
  );
}
