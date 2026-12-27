import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models/weather.dart';
import '../util/headline.dart';
import '../util/wmo.dart';

/// Everything the painter needs, resolved from real data for one instant.
class AtmosphereState {
  final Color skyTop;
  final Color skyMid;
  final Color skyBottom;
  final Color sunColor;
  final double sunGlow;
  final double sunProgress; // 0..1 across the arc, or -1 when below horizon
  final bool isNight;
  final double moonProgress; // 0..1 across the night arc, or -1
  final double moonIllumination;
  final ParticleKind particles;
  final double particleIntensity; // 0..1
  final double haze; // 0..1 milky veil
  final double warmOverlay; // 0..1 golden hour
  final double greyWash; // 0..1 overcast desaturation
  final double starOpacity;
  final bool harmattan;

  const AtmosphereState({
    required this.skyTop,
    required this.skyMid,
    required this.skyBottom,
    required this.sunColor,
    required this.sunGlow,
    required this.sunProgress,
    required this.isNight,
    required this.moonProgress,
    required this.moonIllumination,
    required this.particles,
    required this.particleIntensity,
    required this.haze,
    required this.warmOverlay,
    required this.greyWash,
    required this.starOpacity,
    required this.harmattan,
  });

  static AtmosphereState lerp(AtmosphereState a, AtmosphereState b, double t) {
    final x = clamp01(t);
    return AtmosphereState(
      skyTop: Color.lerp(a.skyTop, b.skyTop, x)!,
      skyMid: Color.lerp(a.skyMid, b.skyMid, x)!,
      skyBottom: Color.lerp(a.skyBottom, b.skyBottom, x)!,
      sunColor: Color.lerp(a.sunColor, b.sunColor, x)!,
      sunGlow: lerpD(a.sunGlow, b.sunGlow, x),
      sunProgress: a.sunProgress < 0 || b.sunProgress < 0
          ? (x < 0.5 ? a.sunProgress : b.sunProgress)
          : lerpD(a.sunProgress, b.sunProgress, x),
      isNight: x < 0.5 ? a.isNight : b.isNight,
      moonProgress: a.moonProgress < 0 || b.moonProgress < 0
          ? (x < 0.5 ? a.moonProgress : b.moonProgress)
          : lerpD(a.moonProgress, b.moonProgress, x),
      moonIllumination: lerpD(a.moonIllumination, b.moonIllumination, x),
      particles: x < 0.5 ? a.particles : b.particles,
      particleIntensity: lerpD(a.particleIntensity, b.particleIntensity, x),
      haze: lerpD(a.haze, b.haze, x),
      warmOverlay: lerpD(a.warmOverlay, b.warmOverlay, x),
      greyWash: lerpD(a.greyWash, b.greyWash, x),
      starOpacity: lerpD(a.starOpacity, b.starOpacity, x),
      harmattan: x < 0.5 ? a.harmattan : b.harmattan,
    );
  }
}

enum ParticleKind { none, rain, snow, dust }

/// Builds an [AtmosphereState] from a bundle at a given instant.
///
/// The sky is driven by the *real* sunrise and sunset for that day, not by
/// clock hours, so a Lagos winter evening and a London one look different.
class AtmosphereEngine {
  static AtmosphereState resolve({
    required WeatherBundle bundle,
    required DateTime atUtc,
    required HarmattanVerdict harmattan,
  }) {
    final hour = bundle.hourAt(atUtc);
    final sun = bundle.sunTimesFor(atUtc);
    final local = bundle.local(atUtc);

    final tempC = hour?.temperature ?? bundle.current.temperature;
    final code = hour?.weatherCode ?? bundle.current.weatherCode;
    final cloud = hour?.cloudCover ?? bundle.current.cloudCover;
    final mm = hour?.precipitationMm ?? bundle.current.precipitationMm;
    final humidity = hour?.humidity ?? bundle.current.humidity;

    // --- sun / moon position -------------------------------------------
    double sunProgress = -1;
    double moonProgress = -1;
    var isNight = false;

    if (sun != null) {
      final rise = sun.sunrise;
      final set = sun.sunset;
      if (atUtc.isAfter(rise) && atUtc.isBefore(set)) {
        final total = set.difference(rise).inSeconds;
        final done = atUtc.difference(rise).inSeconds;
        sunProgress = total <= 0 ? 0.5 : clamp01(done / total);
      } else {
        isNight = true;
        // Night arc: from sunset to the next sunrise.
        final nextRise =
            bundle.nextSunriseAfter(atUtc) ?? set.add(const Duration(hours: 12));
        final start = atUtc.isBefore(rise)
            ? set.subtract(const Duration(days: 1))
            : set;
        final total = nextRise.difference(start).inSeconds;
        final done = atUtc.difference(start).inSeconds;
        moonProgress = total <= 0 ? 0.5 : clamp01(done / total);
      }
    } else {
      // No sun data at all — fall back to a 6am/6pm assumption.
      final h = local.hour + local.minute / 60.0;
      if (h >= 6 && h < 18) {
        sunProgress = (h - 6) / 12;
      } else {
        isNight = true;
        final nightHour = h >= 18 ? h - 18 : h + 6;
        moonProgress = nightHour / 12;
      }
    }

    // --- sky palette ----------------------------------------------------
    final palette = _palette(
      sunProgress: sunProgress,
      isNight: isNight,
      cloud: cloud,
      harmattan: harmattan,
    );

    // --- particles ------------------------------------------------------
    var kind = ParticleKind.none;
    var intensity = 0.0;
    if (Wmo.isSnow(code)) {
      kind = ParticleKind.snow;
      intensity = clamp01(0.35 + Wmo.severity(code) * 0.5);
    } else if (Wmo.isRain(code) || mm > 0.05) {
      kind = ParticleKind.rain;
      // Rain intensity scales with actual mm/h, not just the code.
      intensity = clamp01(0.15 + (mm / 6.0).clamp(0.0, 1.0) * 0.85);
    } else if (harmattan.isActive) {
      kind = ParticleKind.dust;
      intensity = harmattan.level == HarmattanLevel.likely ? 0.85 : 0.5;
    } else if (humidity < 30 && cloud < 40 && tempC > 24) {
      // Dry, bright, hot — a few dust motes anyway.
      kind = ParticleKind.dust;
      intensity = 0.18;
    }

    // --- overlays -------------------------------------------------------
    final warm = _goldenHour(sunProgress, isNight);
    final grey = clamp01((cloud - 55) / 45) * (isNight ? 0.35 : 0.6);
    final haze = harmattan.level == HarmattanLevel.likely
        ? 0.55
        : harmattan.level == HarmattanLevel.possible
            ? 0.3
            : clamp01((cloud - 70) / 30) * 0.15;

    return AtmosphereState(
      skyTop: palette.top,
      skyMid: palette.mid,
      skyBottom: palette.bottom,
      sunColor: palette.sun,
      sunGlow: palette.glow,
      sunProgress: sunProgress,
      isNight: isNight,
      moonProgress: moonProgress,
      moonIllumination: 0.82,
      particles: kind,
      particleIntensity: intensity,
      haze: haze,
      warmOverlay: warm,
      greyWash: grey,
      starOpacity: isNight ? clamp01(1 - cloud / 100) * 0.9 : 0.0,
      harmattan: harmattan.isActive,
    );
  }

  /// Golden hour: strongest just after sunrise and just before sunset.
  static double _goldenHour(double sunProgress, bool isNight) {
    if (isNight || sunProgress < 0) return 0;
    // Peaks at 0.0 and 1.0, zero in the middle of the day.
    final edge = math.min(sunProgress, 1 - sunProgress);
    return clamp01(1 - edge / 0.18) * 0.55;
  }

  static _Palette _palette({
    required double sunProgress,
    required bool isNight,
    required double cloud,
    required HarmattanVerdict harmattan,
  }) {
    // Anchor colours, tuned by eye.
    const dawnTop = Color(0xFF2E3A6B);
    const dawnMid = Color(0xFFB96A4B);
    const dawnBottom = Color(0xFFF2B36B);

    const dayTop = Color(0xFF2C6FB5);
    const dayMid = Color(0xFF5FA8DC);
    const dayBottom = Color(0xFFBFE0F2);

    const duskTop = Color(0xFF2A2A55);
    const duskMid = Color(0xFF8E4A63);
    const duskBottom = Color(0xFFE08A5B);

    const nightTop = Color(0xFF060B18);
    const nightMid = Color(0xFF0E1A33);
    const nightBottom = Color(0xFF1B2A47);

    const harmTop = Color(0xFF8A6A3E);
    const harmMid = Color(0xFFC9A46A);
    const harmBottom = Color(0xFFE8D3A8);

    Color top;
    Color mid;
    Color bottom;
    Color sun;
    double glow;

    if (isNight) {
      top = nightTop;
      mid = nightMid;
      bottom = nightBottom;
      sun = const Color(0xFFDCE6F5);
      glow = 0.35;
    } else {
      final p = clamp01(sunProgress);
      if (p < 0.5) {
        // dawn -> day
        final t = smoothstep(p / 0.5);
        top = Color.lerp(dawnTop, dayTop, t)!;
        mid = Color.lerp(dawnMid, dayMid, t)!;
        bottom = Color.lerp(dawnBottom, dayBottom, t)!;
      } else {
        // day -> dusk
        final t = smoothstep((p - 0.5) / 0.5);
        top = Color.lerp(dayTop, duskTop, t)!;
        mid = Color.lerp(dayMid, duskMid, t)!;
        bottom = Color.lerp(dayBottom, duskBottom, t)!;
      }
      sun = const Color(0xFFFFF3D0);
      glow = 0.9;
    }

    // Overcast pulls everything toward a flat grey.
    final greyAmount = clamp01((cloud - 60) / 40) * (isNight ? 0.25 : 0.45);
    if (greyAmount > 0) {
      const grey = Color(0xFF8C97A3);
      top = Color.lerp(top, grey, greyAmount * 0.7)!;
      mid = Color.lerp(mid, grey, greyAmount * 0.8)!;
      bottom = Color.lerp(bottom, grey, greyAmount * 0.9)!;
      glow *= 1 - greyAmount * 0.8;
    }

    // Harmattan: milky amber, low contrast.
    if (harmattan.isActive) {
      final a = harmattan.level == HarmattanLevel.likely ? 0.75 : 0.45;
      top = Color.lerp(top, harmTop, a)!;
      mid = Color.lerp(mid, harmMid, a)!;
      bottom = Color.lerp(bottom, harmBottom, a)!;
      sun = Color.lerp(sun, const Color(0xFFFFE9B8), a)!;
      glow *= 1 - a * 0.5;
    }

    return _Palette(top: top, mid: mid, bottom: bottom, sun: sun, glow: glow);
  }
}

class _Palette {
  final Color top;
  final Color mid;
  final Color bottom;
  final Color sun;
  final double glow;
  const _Palette({
    required this.top,
    required this.mid,
    required this.bottom,
    required this.sun,
    required this.glow,
  });
}

/// A single particle. Mutable and reused — no allocation per frame.
class Particle {
  double x;
  double y;
  double vx;
  double vy;
  double size;
  double phase;
  double opacity;

  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.phase,
    required this.opacity,
  });
}

/// The painter. One CustomPainter draws sky, sun/moon, stars, particles and
/// overlays — a single layer, so it stays cheap on mid-range Android.
class AtmospherePainter extends CustomPainter {
  final AtmosphereState state;
  final List<Particle> particles;
  final double time; // seconds, for drift

  AtmospherePainter({
    required this.state,
    required this.particles,
    required this.time,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Nothing may paint outside the box. Without this a layer that overshoots
    // (a glow, a streak) can leave the edge of the screen unpainted.
    canvas.clipRect(rect);

    // 1. Sky gradient.
    final sky = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, 0),
        Offset(0, size.height),
        [state.skyTop, state.skyMid, state.skyBottom],
        [0.0, 0.55, 1.0],
      );
    canvas.drawRect(rect, sky);

    // 2. Stars (night only).
    if (state.starOpacity > 0.01) {
      _paintStars(canvas, size);
    }

    // 3. Sun or moon.
    if (state.isNight && state.moonProgress >= 0) {
      _paintMoon(canvas, size);
    } else if (!state.isNight && state.sunProgress >= 0) {
      _paintSun(canvas, size);
    }

    // 4. Particles.
    if (state.particles != ParticleKind.none && particles.isNotEmpty) {
      _paintParticles(canvas, size);
    }

    // 5. Warm golden-hour overlay.
    if (state.warmOverlay > 0.01) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, size.height * 0.35),
            Offset(0, size.height),
            [
              const Color(0xFFFFB86B).withValues(alpha: 0),
              const Color(0xFFFFB86B)
                  .withValues(alpha: state.warmOverlay * 0.55),
            ],
          ),
      );
    }

    // 6. Overcast grey wash.
    if (state.greyWash > 0.01) {
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFF6E7A88)
              .withValues(alpha: state.greyWash * 0.35),
      );
    }

    // 7. Harmattan / haze veil — milky yellow, strongest at the horizon.
    if (state.haze > 0.01) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, size.height * 0.15),
            Offset(0, size.height),
            [
              const Color(0xFFE8C98A).withValues(alpha: state.haze * 0.18),
              const Color(0xFFE8C98A).withValues(alpha: state.haze * 0.62),
            ],
          ),
      );
    }
  }

  void _paintStars(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    // Deterministic star field so it does not shimmer between frames.
    final rnd = math.Random(7);
    for (var i = 0; i < 70; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height * 0.62;
      final r = 0.5 + rnd.nextDouble() * 1.1;
      final twinkle = 0.55 + 0.45 * math.sin(time * 0.7 + i * 1.7);
      paint.color =
          Colors.white.withValues(alpha: state.starOpacity * twinkle * 0.85);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  void _paintSun(Canvas canvas, Size size) {
    // Arc across the top: left at sunrise, right at sunset.
    final p = clamp01(state.sunProgress);
    final x = size.width * (0.12 + 0.76 * p);
    final arc = math.sin(math.pi * p);
    final y = size.height * (0.46 - 0.30 * arc);
    final center = Offset(x, y);

    // Soft glow.
    final glowRadius = size.width * (0.30 + 0.10 * arc);
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          glowRadius,
          [
            state.sunColor.withValues(alpha: 0.55 * state.sunGlow),
            state.sunColor.withValues(alpha: 0.0),
          ],
        ),
    );

    // Disc.
    canvas.drawCircle(
      center,
      size.width * 0.055,
      Paint()..color = state.sunColor.withValues(alpha: 0.95),
    );
  }

  void _paintMoon(Canvas canvas, Size size) {
    final p = clamp01(state.moonProgress);
    final x = size.width * (0.14 + 0.72 * p);
    final arc = math.sin(math.pi * p);
    final y = size.height * (0.44 - 0.26 * arc);
    final center = Offset(x, y);
    final r = size.width * 0.042;

    // Soft glow.
    final glowRadius = r * 4.2;
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          glowRadius,
          [
            const Color(0xFFDCE6F5).withValues(alpha: 0.30),
            const Color(0xFFDCE6F5).withValues(alpha: 0.0),
          ],
        ),
    );

    // Disc.
    canvas.drawCircle(
      center,
      r,
      Paint()..color = const Color(0xFFF2F6FF).withValues(alpha: 0.95),
    );

    // A soft crater shadow so it reads as a moon, not a dot.
    canvas.drawCircle(
      center.translate(r * 0.35, -r * 0.2),
      r * 0.72,
      Paint()..color = const Color(0xFFC9D4E6).withValues(alpha: 0.35),
    );
  }

  void _paintParticles(Canvas canvas, Size size) {
    final paint = Paint()..strokeCap = StrokeCap.round;

    switch (state.particles) {
      case ParticleKind.rain:
        paint
          ..color = Colors.white
              .withValues(alpha: 0.30 + 0.35 * state.particleIntensity)
          ..strokeWidth = 1.1 + state.particleIntensity * 0.9;
        for (final p in particles) {
          final len = 10 + p.size * 14 * state.particleIntensity;
          canvas.drawLine(
            Offset(p.x, p.y),
            Offset(p.x - len * 0.22, p.y + len),
            paint,
          );
        }
      case ParticleKind.snow:
        paint.color = Colors.white
            .withValues(alpha: 0.55 + 0.3 * state.particleIntensity);
        for (final p in particles) {
          canvas.drawCircle(Offset(p.x, p.y), p.size * 1.6, paint);
        }
      case ParticleKind.dust:
        paint.color = const Color(0xFFFFE2A8)
            .withValues(alpha: 0.18 + 0.30 * state.particleIntensity);
        for (final p in particles) {
          final wobble = math.sin(time * 0.6 + p.phase) * 6;
          canvas.drawCircle(
            Offset(p.x + wobble, p.y),
            p.size * 1.1,
            paint,
          );
        }
      case ParticleKind.none:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant AtmospherePainter old) =>
      old.time != time ||
      old.state != state ||
      old.particles != particles;
}

/// Owns the particle simulation and the animation clock.
class AtmosphereView extends StatefulWidget {
  final AtmosphereState state;
  final bool animate;

  const AtmosphereView({
    super.key,
    required this.state,
    this.animate = true,
  });

  @override
  State<AtmosphereView> createState() => _AtmosphereViewState();
}

class _AtmosphereViewState extends State<AtmosphereView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<Particle> _particles = [];
  double _time = 0;
  Size _lastSize = Size.zero;
  ParticleKind _builtFor = ParticleKind.none;
  double _builtIntensity = -1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (widget.animate) _ticker.start();
  }

  @override
  void didUpdateWidget(covariant AtmosphereView old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_ticker.isActive) {
      _ticker.start();
    } else if (!widget.animate && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    const dt = 1 / 60.0;
    _time = elapsed.inMilliseconds / 1000.0;
    _step(dt);
    setState(() {});
  }

  void _step(double dt) {
    final size = _lastSize;
    if (size == Size.zero) return;
    final kind = widget.state.particles;
    final intensity = widget.state.particleIntensity;

    for (final p in _particles) {
      switch (kind) {
        case ParticleKind.rain:
          p.y += p.vy * (0.6 + intensity * 1.4) * dt * 60;
          p.x += p.vx * dt * 60;
          if (p.y > size.height + 20) {
            p.y = -20;
            p.x = math.Random().nextDouble() * size.width;
          }
          // Rain drifts left, so a streak that leaves the left edge re-enters
          // on the right. Without this the field slowly starves on one side
          // and the rain stops covering the full width.
          if (p.x < -20) p.x = size.width + 20;
        case ParticleKind.snow:
          p.y += p.vy * 0.35 * dt * 60;
          p.x += math.sin(_time * 0.8 + p.phase) * 0.5;
          if (p.y > size.height + 10) {
            p.y = -10;
            p.x = math.Random().nextDouble() * size.width;
          }
          if (p.x < -10) p.x = size.width + 10;
          if (p.x > size.width + 10) p.x = -10;
        case ParticleKind.dust:
          p.x += p.vx * 0.25 * dt * 60;
          p.y += math.sin(_time * 0.4 + p.phase) * 0.12;
          if (p.x > size.width + 10) {
            p.x = -10;
            p.y = math.Random().nextDouble() * size.height;
          }
          if (p.x < -10) p.x = size.width + 10;
        case ParticleKind.none:
          break;
      }
    }
  }

  void _buildParticles(Size size) {
    final kind = widget.state.particles;
    final intensity = widget.state.particleIntensity;
    if (kind == _builtFor &&
        (intensity - _builtIntensity).abs() < 0.15 &&
        _particles.isNotEmpty) {
      return;
    }
    if (kind == ParticleKind.none) {
      _builtFor = ParticleKind.none;
      _builtIntensity = intensity;
      if (_particles.isNotEmpty) _particles.clear();
      return;
    }
    _builtFor = kind;
    _builtIntensity = intensity;
    _particles.clear();

    // 60–120 particles, scaled by intensity. Hard cap keeps it smooth.
    final count = (60 + 60 * intensity).round().clamp(60, 120);
    final rnd = math.Random(42);
    for (var i = 0; i < count; i++) {
      _particles.add(Particle(
        x: rnd.nextDouble() * size.width,
        y: rnd.nextDouble() * size.height,
        vx: kind == ParticleKind.dust
            ? 0.4 + rnd.nextDouble() * 0.8
            : -0.6 - rnd.nextDouble() * 0.8,
        vy: kind == ParticleKind.rain
            ? 6 + rnd.nextDouble() * 8
            : 0.6 + rnd.nextDouble() * 1.2,
        size: 0.6 + rnd.nextDouble() * 1.4,
        phase: rnd.nextDouble() * math.pi * 2,
        opacity: 0.4 + rnd.nextDouble() * 0.6,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Fill whatever box we are handed. If the parent is unbounded (a
        // Column, say) fall back to the screen, so the sky can never collapse
        // to a zero-width strip with a bare edge beside it.
        final screen = MediaQuery.sizeOf(context);
        final w = constraints.hasBoundedWidth && constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : screen.width;
        final h = constraints.hasBoundedHeight && constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : screen.height;
        final size = Size(w, h);

        if (size != _lastSize) {
          _lastSize = size;
          _builtFor = ParticleKind.none; // force a rebuild at the new size
        }
        _buildParticles(size);
        return RepaintBoundary(
          // SizedBox.expand makes the paint surface exactly the parent's box,
          // so every layer spans the full width and height.
          child: SizedBox.expand(
            child: CustomPaint(
              painter: AtmospherePainter(
                state: widget.state,
                particles: _particles,
                time: _time,
              ),
            ),
          ),
        );
      },
    );
  }
}
