import 'dart:async';

import 'package:cirra/atmosphere/atmosphere.dart';
import 'package:cirra/data/cache.dart';
import 'package:cirra/data/location_service.dart';
import 'package:cirra/data/open_meteo.dart';
import 'package:cirra/data/repository.dart';
import 'package:cirra/data/update_service.dart';
import 'package:cirra/main.dart';
import 'package:cirra/models/weather.dart';
import 'package:cirra/state.dart';
import 'package:cirra/theme.dart';
import 'package:cirra/util/format.dart';
import 'package:cirra/util/headline.dart';
import 'package:cirra/util/wmo.dart';
import 'package:cirra/widgets/dock.dart';
import 'package:cirra/widgets/scrubber.dart';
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

    // BUG 5: season + low humidity + NE wind alone used to reach "possible"
    // with no dust at all, so London on a dry winter day got a harmattan
    // warning. Dust is now a hard gate.
    test('London with a dry NE wind and no dust is NOT harmattan', () {
      final v = HarmattanDetector.detect(
        bundle: _bundle(
          dust: 3,
          pm10: 12,
          humidity: 30,
          windDir: 45,
          windSpeed: 22,
          month: 1,
          lat: 51.5074,
          lon: -0.1278,
        ),
        atUtc: DateTime.utc(2026, 1, 15, 12),
      );
      expect(v.level, HarmattanLevel.none);
      expect(v.isActive, isFalse);
    });

    // Same dry NE wind, but in Lagos in December with real dust: this IS a
    // harmattan and must still fire.
    test('Lagos in December with dust IS harmattan', () {
      final v = HarmattanDetector.detect(
        bundle: _bundle(
          dust: 300,
          pm10: 400,
          humidity: 25,
          windDir: 45,
          windSpeed: 18,
          month: 12,
          lat: 6.5244,
          lon: 3.3792,
        ),
        atUtc: DateTime.utc(2026, 12, 15, 12),
      );
      expect(v.level, HarmattanLevel.likely);
      expect(v.isActive, isTrue);
    });

    // Dusty conditions outside West Africa must never be called harmattan.
    test('dusty air outside West Africa is not harmattan', () {
      final v = HarmattanDetector.detect(
        bundle: _bundle(
          dust: 300,
          pm10: 400,
          humidity: 20,
          windDir: 45,
          windSpeed: 20,
          month: 1,
          lat: 40.7128,
          lon: -74.0060,
        ),
        atUtc: DateTime.utc(2026, 1, 15, 12),
      );
      expect(v.level, HarmattanLevel.none);
    });

    test('inWestAfrica covers the region and excludes Europe', () {
      expect(HarmattanDetector.inWestAfrica(6.5, 3.4), isTrue); // Lagos
      expect(HarmattanDetector.inWestAfrica(9.1, 7.4), isTrue); // Abuja
      expect(HarmattanDetector.inWestAfrica(5.6, -0.2), isTrue); // Accra
      expect(HarmattanDetector.inWestAfrica(51.5, -0.1), isFalse); // London
      expect(HarmattanDetector.inWestAfrica(40.7, -74.0), isFalse); // NYC
    });
  });

  // BUG 5: the warning used to replace the whole headline, hiding the weather.
  group('harmattan badge', () {
    test('keeps the weather headline and adds a badge', () {
      final b = _bundle(
        dust: 300,
        pm10: 400,
        humidity: 25,
        windDir: 45,
        windSpeed: 18,
        month: 12,
        temp: 31,
        lat: 6.5244,
        lon: 3.3792,
      );
      final verdict = HarmattanDetector.detect(
        bundle: b,
        atUtc: DateTime.utc(2026, 12, 15, 12),
      );
      final h = HeadlineBuilder.build(
        bundle: b,
        fahrenheit: false,
        harmattan: verdict,
      );
      // The real weather sentence survives.
      expect(h.text, isNot(contains('Harmattan')));
      expect(h.text, contains('Hot'));
      // The warning is a badge.
      expect(h.harmattan, isTrue);
      expect(h.badge, isNotNull);
      expect(h.badge, contains('Harmattan'));
    });

    test('no badge when there is no verdict', () {
      final b = _bundle(
        dust: 5,
        pm10: 10,
        humidity: 80,
        windDir: 200,
        windSpeed: 8,
        month: 7,
      );
      final h = HeadlineBuilder.build(
        bundle: b,
        fahrenheit: false,
        harmattan: HarmattanVerdict.none,
      );
      expect(h.harmattan, isFalse);
      expect(h.badge, isNull);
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

  // Regression: switching city mid-refresh used to show the wrong city.
  // refresh() returned early while _isRefreshing, so the new city's fetch was
  // dropped and the old response then overwrote the bundle and the cache.
  group('city switch race', () {
    test('a superseded fetch cannot overwrite the newer city', () async {
      final api = _ControllableApi();
      final cache = _RecordingCache();
      final c = WeatherController(api: api, cache: cache);

      const lagos = SavedPlace(name: 'Lagos', latitude: 6.5, longitude: 3.4);
      const abuja = SavedPlace(name: 'Abuja', latitude: 9.1, longitude: 7.4);

      // Start on Lagos and leave its fetch in flight.
      final first = c.setPlace(lagos);
      await Future<void>.delayed(Duration.zero);
      expect(api.pending, 1, reason: 'Lagos fetch should be in flight');

      // Switch to Abuja while Lagos is still in flight. The new fetch must
      // NOT be dropped.
      final second = c.setPlace(abuja);
      await Future<void>.delayed(Duration.zero);
      expect(
        api.pending,
        2,
        reason: 'switching city mid-refresh must start a new fetch',
      );

      // Abuja answers first, then the stale Lagos response lands late.
      api.complete(1, _bundle(
        dust: 10,
        pm10: 20,
        humidity: 60,
        windDir: 180,
        windSpeed: 5,
        month: 12,
        placeName: 'Abuja',
      ));
      await second;

      api.complete(0, _bundle(
        dust: 20,
        pm10: 30,
        humidity: 70,
        windDir: 200,
        windSpeed: 9,
        month: 12,
        placeName: 'Lagos',
      ));
      await first;

      // The late Lagos response must be discarded entirely.
      expect(c.bundle?.placeName, 'Abuja');
      expect(c.place?.name, 'Abuja');
      expect(
        cache.writes.map((b) => b.placeName).toList(),
        ['Abuja'],
        reason: 'only the winning request may write the cache',
      );
      expect(c.isRefreshing, isFalse);
      expect(c.isOffline, isFalse);
    });

    test('a superseded failure does not mark the app offline', () async {
      final api = _ControllableApi();
      final c = WeatherController(api: api, cache: _RecordingCache());

      const lagos = SavedPlace(name: 'Lagos', latitude: 6.5, longitude: 3.4);
      const abuja = SavedPlace(name: 'Abuja', latitude: 9.1, longitude: 7.4);

      final first = c.setPlace(lagos);
      await Future<void>.delayed(Duration.zero);
      final second = c.setPlace(abuja);
      await Future<void>.delayed(Duration.zero);

      api.complete(1, _bundle(
        dust: 10,
        pm10: 20,
        humidity: 60,
        windDir: 180,
        windSpeed: 5,
        month: 12,
        placeName: 'Abuja',
      ));
      await second;

      // The stale Lagos request fails after Abuja already succeeded.
      api.fail(0, const OpenMeteoException('stale timeout'));
      await first;

      expect(c.isOffline, isFalse, reason: 'a stale failure is not our failure');
      expect(c.error, isNull);
      expect(c.bundle?.placeName, 'Abuja');
    });

    test('start() does not overwrite a city chosen while GPS is pending',
        () async {
      final api = _ControllableApi();
      final loc = _ControllableLocation(api);
      final c = WeatherController(
        api: api,
        cache: _RecordingCache(),
        location: loc,
      );

      const abuja = SavedPlace(name: 'Abuja', latitude: 9.1, longitude: 7.4);
      const lagos = SavedPlace(
        name: 'Lagos',
        latitude: 6.5,
        longitude: 3.4,
        isGps: true,
      );

      // First launch: start() waits on GPS.
      final starting = c.start();
      await Future<void>.delayed(Duration.zero);

      // User picks Abuja manually while GPS is still pending.
      final picking = c.setPlace(abuja);
      await Future<void>.delayed(Duration.zero);
      api.complete(0, _bundle(
        dust: 10,
        pm10: 20,
        humidity: 60,
        windDir: 180,
        windSpeed: 5,
        month: 12,
        placeName: 'Abuja',
      ));
      await picking;

      // GPS finishes late with Lagos — it must NOT overwrite Abuja.
      loc.complete(const LocationResult.ok(lagos));
      await starting;

      expect(c.place?.name, 'Abuja');
      expect(c.bundle?.placeName, 'Abuja');
      expect(api.pending, 0);
      expect(c.error, isNull);
    });
  });

  // BUG 8: the in-app updater compares the GitHub release tag with the
  // installed versionName. Getting this wrong means either nagging on the
  // same version or never offering a real update.
  group('update version comparison', () {
    test('a higher version is newer', () {
      expect(UpdateService.isNewerVersion('v1.2.0', '1.1.1'), isTrue);
      expect(UpdateService.isNewerVersion('1.2.0', '1.1.1'), isTrue);
      expect(UpdateService.isNewerVersion('v2.0.0', '1.9.9'), isTrue);
    });

    test('the same version is not newer', () {
      expect(UpdateService.isNewerVersion('v1.2.0', '1.2.0'), isFalse);
      expect(UpdateService.isNewerVersion('1.2.0+27', '1.2.0'), isFalse);
    });

    test('an older version is not newer', () {
      expect(UpdateService.isNewerVersion('v1.1.0', '1.2.0'), isFalse);
      expect(UpdateService.isNewerVersion('v1.0.9', '1.1.0'), isFalse);
    });

    test('a patch bump is newer', () {
      expect(UpdateService.isNewerVersion('v1.1.2', '1.1.1'), isTrue);
    });

    test('a malformed tag is never treated as an update', () {
      expect(UpdateService.isNewerVersion('', '1.2.0'), isFalse);
      expect(UpdateService.isNewerVersion('latest', '1.2.0'), isFalse);
      expect(UpdateService.isNewerVersion('release-2026', '1.2.0'), isFalse);
      expect(UpdateService.isNewerVersion('v1..2', '1.2.0'), isFalse);
      expect(UpdateService.isNewerVersion('1.2.', '1.2.0'), isFalse);
    });

    test('a prerelease tag is not treated as a newer stable release', () {
      expect(UpdateService.isNewerVersion('v1.2.0-rc1', '1.2.0'), isFalse);
      expect(UpdateService.isNewerVersion('v1.2.0-beta2', '1.2.1'), isFalse);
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
    // dock icon appeared to do nothing. This taps all four and asserts each
    // one actually renders its own content, not just that nothing threw.
    testWidgets('every dock icon opens its sheet with content', (tester) async {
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

      // Each dock label must open the sheet whose header it names.
      const expected = {
        'Hourly': 'NEXT 24 HOURS',
        'Forecast': '7 DAYS',
        'Air': 'AIR',
        'Sky': 'SKY',
        'Details': 'DETAILS',
      };

      for (final entry in expected.entries) {
        final label = entry.key;
        final header = entry.value;

        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        expect(
          tester.takeException(),
          isNull,
          reason: 'tapping $label threw',
        );
        expect(
          find.text(header),
          findsOneWidget,
          reason: 'tapping $label did not show the "$header" sheet',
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

    // BUG 1: `clamp(320, screenH - 200)` threw whenever the window was under
    // 520dp, because the lower bound ended up above the upper one. Split
    // screen, landscape and small phones all hit it. Opening a sheet must
    // never throw at any of these sizes.
    testWidgets('opening a sheet never crashes on a short window',
        (tester) async {
      const sizes = [
        Size(360, 480), // small phone
        Size(640, 360), // landscape
        Size(320, 300), // split-screen, very short
        Size(280, 240), // extreme
      ];

      for (final size in sizes) {
        await tester.binding.setSurfaceSize(size);
        // Reset the tree between sizes: pumping a new CirraApp of the same
        // type reuses the existing State, so initState (and therefore the
        // weather load) would not run again.
        await tester.pumpWidget(const SizedBox.shrink());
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

        await tester.tap(find.text('Hourly'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        expect(
          tester.takeException(),
          isNull,
          reason: 'opening a sheet threw at $size',
        );
      }
      await tester.binding.setSurfaceSize(null);
    });

    // BUG 6: every scrubber release attached a new animation listener and
    // never removed the old one. Dragging repeatedly piled up callbacks.
    testWidgets('dragging the scrubber 50 times does not leak listeners',
        (tester) async {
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

      final scrubber = find.byType(Scrubber);
      expect(scrubber, findsOneWidget);

      for (var i = 0; i < 50; i++) {
        await tester.drag(scrubber, const Offset(40, 0));
        await tester.pump(const Duration(milliseconds: 700));
      }

      // No exception, and the app is still responsive.
      expect(tester.takeException(), isNull);
      expect(find.byType(Scrubber), findsOneWidget);
      await tester.binding.setSurfaceSize(null);
    });

    // Regression: HomeScreen's Stack was missing StackFit.expand and its
    // ConstrainedBox had no minWidth, so the Stack shrank to the headline
    // text width and left a bare navy strip down the right edge of the sky
    // and dock.
    testWidgets('atmosphere and dock span the full screen width',
        (tester) async {
      for (final size in [const Size(360, 800), const Size(412, 915)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(const SizedBox.shrink());
        final state = AppState(
          weather: _SeededController(_bundle(
            dust: 5,
            pm10: 10,
            humidity: 80,
            windDir: 200,
            windSpeed: 5,
            month: 7,
            temp: 28,
            code: 0,
            cloud: 10,
          )),
          fahrenheit: false,
        );
        await tester.pumpWidget(CirraApp(state: state));
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        final sky = tester.getRect(find.byType(AtmosphereView));
        expect(sky.left, 0);
        expect(
          sky.width,
          size.width,
          reason: 'atmosphere must fill the full width at $size',
        );
        expect(
          sky.height,
          size.height,
          reason: 'atmosphere must fill the full height at $size',
        );

        final dock = tester.getRect(find.byType(Dock));
        expect(dock.left, 0);
        expect(
          dock.width,
          size.width,
          reason: 'dock must span the full width at $size',
        );
      }
      await tester.binding.setSurfaceSize(null);
    });

    // Regression: tapping another dock tab while a sheet was closing allowed
    // the stale reverse animation's whenComplete callback to dismiss the new
    // sheet.
    testWidgets('switching dock tabs while closing keeps the new sheet open',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      await tester.pumpWidget(const SizedBox.shrink());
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

      await tester.tap(find.text('Hourly'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('NEXT 24 HOURS'), findsOneWidget);

      await tester.tap(find.text('Hourly'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Forecast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));

      expect(tester.takeException(), isNull);
      expect(
        find.text('7 DAYS'),
        findsOneWidget,
        reason: 'a stale reverse animation must not close the new sheet',
      );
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
  String placeName = 'Test',
  double lat = 6.5,
  double lon = 3.4,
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
    placeName: placeName,
    latitude: lat,
    longitude: lon,
    fetchedAt: base,
  );
}

/// An [OpenMeteo] whose fetches stay in flight until the test resolves them,
/// so a city switch can be made mid-refresh deterministically.
class _ControllableApi extends OpenMeteo {
  final List<Completer<WeatherBundle>> _calls = [];

  /// Number of fetches started but not yet completed.
  int get pending => _calls.where((c) => !c.isCompleted).length;

  @override
  Future<WeatherBundle> fetch({
    required double latitude,
    required double longitude,
    required String placeName,
  }) {
    final c = Completer<WeatherBundle>();
    _calls.add(c);
    return c.future;
  }

  void complete(int index, WeatherBundle bundle) {
    if (!_calls[index].isCompleted) _calls[index].complete(bundle);
  }

  void fail(int index, Object error) {
    if (!_calls[index].isCompleted) _calls[index].completeError(error);
  }
}

/// A [LocationService] whose GPS lookup stays in flight until resolved.
class _ControllableLocation extends LocationService {
  _ControllableLocation(super.api);

  final Completer<LocationResult> _completer = Completer<LocationResult>();

  @override
  Future<LocationResult> currentPlace() => _completer.future;

  void complete(LocationResult result) {
    if (!_completer.isCompleted) _completer.complete(result);
  }
}

/// A [WeatherCache] that records every write instead of touching
/// SharedPreferences, so the test can prove only the winning request wrote.
class _RecordingCache extends WeatherCache {
  final List<WeatherBundle> writes = [];

  @override
  Future<WeatherBundle?> read() async => null;

  @override
  Future<void> write(WeatherBundle bundle) async {
    writes.add(bundle);
  }

  @override
  Future<void> clear() async {}
}
