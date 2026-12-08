import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/weather.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/headline.dart';
import '../util/icons.dart';

// ---------------------------------------------------------------------------
// 1. Hourly — next 24 hours, horizontal, with a temperature sparkline
// ---------------------------------------------------------------------------

class HourlySheet extends StatelessWidget {
  final WeatherBundle bundle;
  final bool fahrenheit;

  const HourlySheet({
    super.key,
    required this.bundle,
    required this.fahrenheit,
  });

  @override
  Widget build(BuildContext context) {
    final hours = bundle.upcomingHours(count: 24);
    if (hours.isEmpty) return const _Empty('No hourly data yet.');

    final temps = hours.map((h) => h.temperature).toList();
    final minT = temps.reduce(math.min);
    final maxT = temps.reduce(math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SheetHeader('NEXT 24 HOURS'),
        const SizedBox(height: 14),
        // Sparkline sits above the row so the shape reads at a glance.
        SizedBox(
          height: 54,
          child: CustomPaint(
            painter: _SparklinePainter(
              values: temps,
              min: minT,
              max: maxT,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: hours.length,
            separatorBuilder: (_, __) => const SizedBox(width: 4),
            itemBuilder: (context, i) {
              final h = hours[i];
              final local = bundle.local(h.time);
              final isNow = i == 0;
              return SizedBox(
                width: 62,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isNow ? 'now' : hourLabel(local),
                      style: CirraTheme.sheetLabel.copyWith(
                        color: isNow ? CirraTheme.accent : CirraTheme.inkFaint,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Icon(
                      wmoIcon(h.weatherCode),
                      size: 20,
                      color: CirraTheme.inkSoft,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      degrees(h.temperature, fahrenheit: fahrenheit),
                      style: CirraTheme.sheetValue.copyWith(fontSize: 19),
                    ),
                    const SizedBox(height: 6),
                    // Rain chance only when it matters.
                    if (h.precipitationProbability >= 20)
                      Text(
                        '${h.precipitationProbability.round()}%',
                        style: CirraTheme.sheetLabel.copyWith(
                          fontSize: 10,
                          color: const Color(0xFF9CC8F0),
                        ),
                      )
                    else
                      const SizedBox(height: 12),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final double min;
  final double max;

  _SparklinePainter({
    required this.values,
    required this.min,
    required this.max,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final range = (max - min).abs() < 0.5 ? 1.0 : (max - min);
    final dx = size.width / (values.length - 1);

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = i * dx;
      final norm = (values[i] - min) / range;
      final y = size.height - 8 - norm * (size.height - 16);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = CirraTheme.accent.withValues(alpha: 0.75),
    );

    // A dot on the current hour.
    final norm0 = (values.first - min) / range;
    canvas.drawCircle(
      Offset(0, size.height - 8 - norm0 * (size.height - 16)),
      2.6,
      Paint()..color = CirraTheme.accent,
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.values != values || old.min != min || old.max != max;
}

// ---------------------------------------------------------------------------
// 2. Forecast — 7 days, high/low, rain chance
// ---------------------------------------------------------------------------

class ForecastSheet extends StatelessWidget {
  final WeatherBundle bundle;
  final bool fahrenheit;

  const ForecastSheet({
    super.key,
    required this.bundle,
    required this.fahrenheit,
  });

  @override
  Widget build(BuildContext context) {
    final days = bundle.daily.take(7).toList();
    if (days.isEmpty) return const _Empty('No forecast yet.');

    final nowLocal = bundle.localNow;
    final allMin = days.map((d) => d.tempMin).reduce(math.min);
    final allMax = days.map((d) => d.tempMax).reduce(math.max);
    final span = (allMax - allMin).abs() < 1 ? 1.0 : (allMax - allMin);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SheetHeader('7 DAYS'),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            itemCount: days.length,
            itemBuilder: (context, i) {
              final d = days[i];
              final local = bundle.local(d.date);
              final lo = (d.tempMin - allMin) / span;
              final hi = (d.tempMax - allMin) / span;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    SizedBox(
                      width: 62,
                      child: Text(
                        dayLabel(local, nowLocal),
                        style: CirraTheme.sheetLabel.copyWith(
                          fontSize: 12.5,
                          color: i == 0
                              ? CirraTheme.accent
                              : CirraTheme.inkSoft,
                        ),
                      ),
                    ),
                    Icon(
                      wmoIcon(d.weatherCode),
                      size: 17,
                      color: CirraTheme.inkFaint,
                    ),
                    const SizedBox(width: 10),
                    // Rain chance.
                    SizedBox(
                      width: 38,
                      child: d.precipitationProbabilityMax >= 15
                          ? Text(
                              '${d.precipitationProbabilityMax.round()}%',
                              style: CirraTheme.sheetLabel.copyWith(
                                fontSize: 10.5,
                                color: const Color(0xFF9CC8F0),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    Text(
                      degrees(d.tempMin, fahrenheit: fahrenheit),
                      style: CirraTheme.sheetLabel.copyWith(
                        fontSize: 13,
                        color: CirraTheme.inkFaint,
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Range bar.
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final w = c.maxWidth;
                          return Stack(
                            children: [
                              Container(
                                height: 3,
                                margin:
                                    const EdgeInsets.symmetric(vertical: 6),
                                decoration: BoxDecoration(
                                  color: CirraTheme.inkGhost,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              Positioned(
                                left: w * lo,
                                child: Container(
                                  height: 3,
                                  width: math.max(6, w * (hi - lo)),
                                  margin:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF8FC7F0),
                                        Color(0xFFFFD79A),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 34,
                      child: Text(
                        degrees(d.tempMax, fahrenheit: fahrenheit),
                        textAlign: TextAlign.right,
                        style: CirraTheme.sheetLabel.copyWith(
                          fontSize: 13,
                          color: CirraTheme.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Air — dust, PM10, visibility, harmattan verdict
// ---------------------------------------------------------------------------

class AirSheet extends StatelessWidget {
  final WeatherBundle bundle;
  final HarmattanVerdict harmattan;

  const AirSheet({
    super.key,
    required this.bundle,
    required this.harmattan,
  });

  @override
  Widget build(BuildContext context) {
    final nowUtc = DateTime.now().toUtc();
    final air = bundle.air.at(nowUtc);
    final hour = bundle.hourAt(nowUtc);

    final dust = air?.dust ?? bundle.air.dust;
    final pm10 = air?.pm10 ?? bundle.air.pm10;
    final pm25 = air?.pm25 ?? bundle.air.pm25;
    final vis = hour?.visibilityM;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SheetHeader('AIR'),
        const SizedBox(height: 16),
        // Scrollable so the verdict and metrics never overflow a short screen.
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The verdict, stated plainly.
                  _VerdictCard(harmattan: harmattan),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _Metric(
                          label: 'DUST',
                          value: dust == null ? '\u2014' : '${dust.round()}',
                          unit: '\u00b5g/m\u00b3',
                        ),
                      ),
                      Expanded(
                        child: _Metric(
                          label: 'PM10',
                          value: pm10 == null ? '\u2014' : '${pm10.round()}',
                          unit: '\u00b5g/m\u00b3',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _Metric(
                          label: 'PM2.5',
                          value: pm25 == null ? '\u2014' : '${pm25.round()}',
                          unit: '\u00b5g/m\u00b3',
                        ),
                      ),
                      Expanded(
                        child: _Metric(
                          label: 'VISIBILITY',
                          value: vis == null ? '\u2014' : visibilityLabel(vis),
                          unit: '',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (harmattan.signals.isNotEmpty) ...[
                    Text('SIGNALS', style: CirraTheme.sheetLabel),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: harmattan.signals
                          .map((s) => _Chip(text: s))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _VerdictCard extends StatelessWidget {
  final HarmattanVerdict harmattan;
  const _VerdictCard({required this.harmattan});

  @override
  Widget build(BuildContext context) {
    final active = harmattan.isActive;
    final likely = harmattan.level == HarmattanLevel.likely;
    final color = likely
        ? const Color(0xFFE8B96A)
        : active
            ? const Color(0xFFC9A46A)
            : const Color(0xFF8FC7F0);

    final title = likely
        ? 'Harmattan haze'
        : active
            ? 'Possible harmattan haze'
            : 'Air looks ordinary';

    final body = likely
        ? 'Dust is high, the air is dry and the wind is coming off the '
            'north-east. Visibility is down \u2014 lip balm and a scarf.'
        : active
            ? 'Some of the harmattan signals are lining up, but not all of '
                'them. Worth keeping a scarf handy.'
            : 'No dust signature right now. Nothing to do about the air.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                active ? Icons.grain_rounded : Icons.air_rounded,
                size: 16,
                color: color,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: CirraTheme.sheetLabel.copyWith(
                  fontSize: 12.5,
                  color: color,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            body,
            style: CirraTheme.sheetLabel.copyWith(
              fontSize: 12.5,
              height: 1.45,
              color: CirraTheme.inkSoft,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Details — wind, humidity, UV, pressure, sunrise/sunset
// ---------------------------------------------------------------------------

class DetailsSheet extends StatelessWidget {
  final WeatherBundle bundle;
  final bool fahrenheit;

  const DetailsSheet({
    super.key,
    required this.bundle,
    required this.fahrenheit,
  });

  @override
  Widget build(BuildContext context) {
    final nowUtc = DateTime.now().toUtc();
    final h = bundle.hourAt(nowUtc);
    final c = bundle.current;
    final sun = bundle.sunTimesFor(nowUtc);

    final wind = h?.windSpeed ?? c.windSpeed;
    final windDir = h?.windDirection ?? c.windDirection;
    final humidity = h?.humidity ?? c.humidity;
    final uv = h?.uvIndex ?? 0;
    final pressure = c.pressureHpa;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SheetHeader('DETAILS'),
        const SizedBox(height: 16),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Metric(
                        label: 'WIND ',
                        value: '${wind.round()}',
                        unit: 'km/h ${windDirLabel(windDir)}',
                      ),
                    ),
                    Expanded(
                      child: _Metric(
                        label: 'HUMIDITY',
                        value: '${humidity.round()}',
                        unit: '%',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _Metric(
                        label: 'UV INDEX',
                        value: uv.toStringAsFixed(1),
                        unit: _uvWord(uv),
                      ),
                    ),
                    Expanded(
                      child: _Metric(
                        label: 'PRESSURE',
                        value: '${pressure.round()}',
                        unit: 'hPa',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _Metric(
                        label: 'SUNRISE',
                        value: sun == null
                            ? '\u2014'
                            : timeLabel(bundle.local(sun.sunrise)),
                        unit: '',
                      ),
                    ),
                    Expanded(
                      child: _Metric(
                        label: 'SUNSET',
                        value: sun == null
                            ? '\u2014'
                            : timeLabel(bundle.local(sun.sunset)),
                        unit: '',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _Metric(
                        label: 'FEELS LIKE',
                        value: degrees(c.apparentTemperature,
                            fahrenheit: fahrenheit),
                        unit: '',
                      ),
                    ),
                    Expanded(
                      child: _Metric(
                        label: 'GUSTS',
                        value: '${c.windGusts.round()}',
                        unit: 'km/h',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _uvWord(double uv) {
    if (uv < 3) return 'low';
    if (uv < 6) return 'moderate';
    if (uv < 8) return 'high';
    if (uv < 11) return 'very high';
    return 'extreme';
  }
}

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

class _SheetHeader extends StatelessWidget {
  final String text;
  const _SheetHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Text(text, style: CirraTheme.sheetTitle),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final String unit;

  const _Metric({
    required this.label,
    required this.value,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: CirraTheme.sheetLabel),
        const SizedBox(height: 5),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: CirraTheme.sheetValue),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 5),
              Text(
                unit,
                style: CirraTheme.sheetLabel.copyWith(fontSize: 10.5),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  const _Chip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: CirraTheme.glass,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CirraTheme.glassBorder),
      ),
      child: Text(
        text,
        style: CirraTheme.sheetLabel.copyWith(fontSize: 10.5),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        style: CirraTheme.sheetLabel.copyWith(fontSize: 12.5),
      ),
    );
  }
}
