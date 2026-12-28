import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'celestial.dart';
import '../../models/weather.dart';
import '../../theme.dart';
import '../../util/format.dart';

/// Weather feel for the sky: cloud cover (0..100), dust (µg/m³), visibility (m).
class SkyWeather {
  final double cloudCover;
  final double? dust;
  final double? visibilityM;
  const SkyWeather({
    required this.cloudCover, this.dust, this.visibilityM,
  });
}

/// Mode of the full-screen explorer.
enum SkyMode { explore, follow }

/// One tap-hit result.
class SkyHit {
  final SkyObject object;
  final double altitude;
  final double azimuth;
  SkyHit({
    required this.object, required this.altitude, required this.azimuth,
  });
}

/// Projects horizontal coords (alt/az) onto the screen given the current
/// pan/zoom state.
class SkyProjection {
  final double centerAz; // degrees, 0=N
  final double centerAlt; // degrees
  final double zoom; // degrees per pixel (vertical scale)
  final Size size;

  SkyProjection({
    required this.centerAz, required this.centerAlt,
    required this.zoom, required this.size,
  });

  Offset project(double altitude, double azimuth) {
    final dAz = norm180(azimuth - centerAz);
    final px = dAz / zoom;
    final py = -(altitude - centerAlt) / zoom;
    return Offset(px, py);
  }

  (double altitude, double azimuth) unproject(Offset p) {
    final dAz = p.dx * zoom;
    var az = norm360(centerAz + dAz);
    final alt = centerAlt - p.dy * zoom;
    return (alt.clamp(-90, 90), az);
  }

  bool visible(double altitude, double azimuth) {
    if (altitude < -2) return false;
    final d = norm180(azimuth - centerAz).abs();
    final halfWidth = size.width / 2 / zoom;
    return d <= halfWidth + 3;
  }
}

/// The explorer: a pan/zoomable, tap-able sky dome with optional follow-phone.
class SkyExplorer extends StatefulWidget {
  final WeatherBundle bundle;
  final SkyWeather weather;
  final bool nightVision;
  final bool constellationLabels;
  final bool constellationArt;
  final SkyMode mode;
  final ValueChanged<SkyMode> onModeChanged;

  const SkyExplorer({
    super.key,
    required this.bundle,
    required this.weather,
    this.nightVision = false,
    this.constellationLabels = true,
    this.constellationArt = true,
    this.mode = SkyMode.explore,
    required this.onModeChanged,
  });

  @override
  State<SkyExplorer> createState() => _SkyExplorerState();
}

class _SkyExplorerState extends State<SkyExplorer>
    with SingleTickerProviderStateMixin {
  double _centerAz = 180.0;
  double _centerAlt = 12.0;
  double _zoom = 0.30;

  // Follow-phone (compass + tilt).
  bool _followActive = false;
  double _heading = 0.0;
  double _tilt = 0.0;
  StreamSubscription<MagnetometerEvent>? _magSub;
  StreamSubscription<UserAccelerometerEvent>? _accelSub;

  double _scrubHours = 0;
  late final AnimationController _scrubCtrl;
  VoidCallback? _scrubListener;
  Animation<double>? _scrubAnim;

  SkyHit? _hit;
  LiveSky? _sky;

  DateTime _nowUtc() => DateTime.now().toUtc();
  DateTime get _previewUtc =>
      _nowUtc().add(Duration(minutes: (_scrubHours * 60).round()));

  @override
  void initState() {
    super.initState();
    _scrubCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 620),
    );
    _recompute();
  }

  @override
  void dispose() {
    _magSub?.cancel();
    _accelSub?.cancel();
    if (_scrubListener != null) {
      _scrubCtrl.removeListener(_scrubListener!);
      _scrubListener = null;
    }
    _scrubCtrl.dispose();
    super.dispose();
  }

  void _recompute() {
    final b = widget.bundle;
    _sky = computeLiveSky(
      atUtc: _previewUtc,
      latitude: b.latitude,
      longitude: b.longitude,
      includeConstellations: widget.constellationArt,
    );
    if (mounted) setState(() {});
  }

  void _toggleFollow(bool on) {
    setState(() {
      _followActive = on;
      if (on) {
        widget.onModeChanged(SkyMode.follow);
        _startSensors();
      } else {
        widget.onModeChanged(SkyMode.explore);
        _stopSensors();
      }
    });
  }

  void _startSensors() {
    _magSub = magnetometerEventStream().listen((e) {
      // Compass heading: atan2(y, x), 0 = north, clockwise.
      var h = math.atan2(e.y, e.x) * 180 / math.pi;
      if (h < 0) h += 360;
      if (!mounted) return;
      setState(() {
        _heading = h;
        _centerAz = norm360(h); // phone's heading = direction you face
      });
    });
    _accelSub = userAccelerometerEventStream().listen((e) {
      // Tilt: how much the phone is tipped up from flat (toward the sky).
      // gravity z is roughly -9.8 when flat facing up; tilting up lifts the top.
      final tilt = math.atan2(e.z, math.sqrt(e.x * e.x + e.y * e.y)) * 180 / math.pi;
      final degrees = (tilt + 90).clamp(0.0, 90.0); // 0=flat, 90=pointing up
      if (!mounted) return;
      setState(() {
        _tilt = degrees;
        _centerAlt = degrees - 45; // phone up = look higher in the sky
      });
      _recompute();
    });
  }

  void _stopSensors() {
    _magSub?.cancel();
    _accelSub?.cancel();
    _magSub = null;
    _accelSub = null;
  }

  void _onScrub(double hours) {
    setState(() => _scrubHours = hours.clamp(0.0, 24.0));
    _recompute();
  }

  void _releaseScrub() {
    if (_scrubListener != null) {
      _scrubCtrl.removeListener(_scrubListener!);
      _scrubListener = null;
    }
    final from = _scrubHours;
    _scrubAnim = Tween<double>(begin: from, end: 0).animate(
      CurvedAnimation(parent: _scrubCtrl, curve: Curves.easeOutCubic),
    );
    void listener() {
      if (!mounted) return;
      setState(() => _scrubHours = _scrubAnim?.value ?? 0);
      _recompute();
    }
    _scrubListener = listener;
    _scrubCtrl.addListener(listener);
    _scrubCtrl.forward(from: 0).whenComplete(() {
      if (_scrubListener != null) {
        _scrubCtrl.removeListener(_scrubListener!);
        _scrubListener = null;
      }
      if (mounted) setState(() => _scrubHours = 0);
    });
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_followActive) return;
    setState(() {
      _centerAz = norm360(_centerAz - d.delta.dx * _zoom);
      _centerAlt = (_centerAlt + d.delta.dy * _zoom).clamp(-80.0, 80.0);
    });
    _recompute();
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (_followActive) return;
    setState(() {
      _zoom = (_zoom / d.scale).clamp(0.06, 2.0);
    });
    _recompute();
  }

  void _onTapUp(TapUpDetails d, Size size) {
    final proj = SkyProjection(
      centerAz: _centerAz, centerAlt: _centerAlt, zoom: _zoom, size: size,
    );
    final center = Offset(size.width / 2, size.height / 2);
    final (alt, az) = proj.unproject(d.localPosition - center);

    SkyHit? best;
    double bestDist = double.infinity;
    final sky = _sky;
    if (sky == null) return;
    for (final obj in sky.objects) {
      if (!obj.aboveHorizon) continue;
      final dAz = norm180(obj.azimuth - az).abs();
      final dAlt = (obj.altitude - alt).abs();
      final dist = math.sqrt(dAz * dAz + dAlt * dAlt);
      // Hit radius: brighter objects are easier to tap; zoom makes targets bigger.
      final hitRadius = (6.0 / _zoom) * obj.object.brightness();
      if (dist <= hitRadius && dist < bestDist) {
        bestDist = dist;
        best = SkyHit(
          object: obj.object, altitude: obj.altitude, azimuth: obj.azimuth,
        );
      }
    }
    setState(() => _hit = best);
  }

  @override
  Widget build(BuildContext context) {
    final sky = _sky;
    if (sky == null) return const _SkyLoading();

    final proj = SkyProjection(
      centerAz: _centerAz, centerAlt: _centerAlt, zoom: _zoom,
      size: MediaQuery.sizeOf(context),
    );

    final sun = sky.objects.firstWhere(
      (o) => o.object.kind == SkyObjectKind.sun,
      orElse: () => SkyPosition(
        object: theSun, altitude: -1, azimuth: 0, aboveHorizon: false,
      ),
    );
    final night = sun.altitude < -6;

    final zenith = night
        ? (widget.nightVision ? const Color(0xFF082208) : const Color(0xFF060B18))
        : const Color(0xFF2C6FB5);
    final horizon = night
        ? (widget.nightVision ? const Color(0xFF0B3D0B) : const Color(0xFF1B2A47))
        : _horizonColor();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanUpdate: _onPanUpdate,
      onScaleUpdate: _onScaleUpdate,
      onTapUp: (d) => _onTapUp(d, MediaQuery.sizeOf(context)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _DomePainter(
                sky: sky, proj: proj, weather: widget.weather,
                nightVision: widget.nightVision, night: night,
              ),
            ),
          ),

          // Follow-phone toggle.
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            right: 8,
            child: _FollowToggle(
              active: _followActive,
              onChanged: _toggleFollow,
            ),
          ),

          // Constellation labels.
          if (widget.constellationLabels && sky.lines.isNotEmpty)
            ..._buildConstellationLabels(sky, proj, MediaQuery.sizeOf(context)),

          // Time scrubber (bottom).
          Positioned(
            left: 0, right: 0, bottom: 70,
            child: _ScrubberBar(
              hours: _scrubHours,
              onChanged: _onScrub,
              onRelease: _releaseScrub,
              label: _scrubHours < 0.15
                  ? 'now'
                  : timeLabel(widget.bundle.local(_previewUtc)),
            ),
          ),

          // Tap detail card.
          if (_hit != null)
            _DetailCard(hit: _hit!),

          // Compass rose (explore mode only).
          if (!_followActive)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 10,
              left: 0, right: 0,
              child: Center(child: _CompassRose(centerAz: _centerAz)),
            ),
        ],
      ),
    );
  }

  Color _horizonColor() {
    final c = widget.weather.cloudCover;
    final dust = widget.weather.dust ?? 0;
    final grey = clamp01((c - 60) / 40);
    final dusty = clamp01(dust / 150);
    return Color.lerp(
      const Color(0xFFBFE0F2), const Color(0xFFE8C98A), dusty * 0.5 + grey * 0.4)!;
  }

  List<Widget> _buildConstellationLabels(LiveSky sky, SkyProjection proj, Size size) {
    final out = <Widget>[];
    final seen = <String>{};
    for (final line in sky.lines) {
      if (seen.contains(line.name)) continue;
      seen.add(line.name);
      if (!line.aUp && !line.bUp) continue;
      final alt = (line.altA + line.altB) / 2;
      final az = (line.azA + line.azB) / 2;
      if (!proj.visible(alt, az)) continue;
      final p = proj.project(alt, az);
      out.add(
        Positioned(
          left: size.width / 2 + p.dx - 40,
          top: size.height / 2 + p.dy - 10,
          width: 80,
          child: Text(
            line.name,
            style: const TextStyle(
              color: const Color(0xB3FFFFFF), fontSize: 10,
              fontWeight: FontWeight.w500, letterSpacing: 0.6,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return out;
  }
}

class _SkyLoading extends StatelessWidget {
  const _SkyLoading();
  @override
  Widget build(BuildContext context) {
    return Container(
      color: CirraTheme.bg,
      child: const Center(
        child: CircularProgressIndicator(strokeWidth: 2, color: CirraTheme.inkFaint),
      ),
    );
  }
}

class _DomePainter extends CustomPainter {
  final LiveSky sky;
  final SkyProjection proj;
  final SkyWeather weather;
  final bool nightVision;
  final bool night;

  _DomePainter({
    required this.sky, required this.proj, required this.weather,
    required this.nightVision, required this.night,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    final zenith = night
        ? (nightVision ? const Color(0xFF082208) : const Color(0xFF060B18))
        : const Color(0xFF2C6FB5);
    final horizon = night
        ? (nightVision ? const Color(0xFF0B3D0B) : const Color(0xFF1B2A47))
        : _horizonColor();

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = ui.Gradient.linear(
        Offset(0, size.height * 0.35), Offset(0, size.height), [zenith, horizon],
      ),
    );

    // Constellation lines.
    for (final line in sky.lines) {
      if (!line.aUp && !line.bUp) continue;
      final sa = center + proj.project(line.altA, line.azA);
      final sb = center + proj.project(line.altB, line.azB);
      if (!_onScreen(sa, size) && !_onScreen(sb, size)) continue;
      canvas.drawLine(
        sa, sb,
        Paint()
          ..color = const Color(0xFF8FA3C2).withValues(alpha: 0.45)
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke,
      );
    }

    // Objects.
    final rnd = math.Random(7);
    for (final obj in sky.objects) {
      if (!obj.aboveHorizon) continue;
      if (!proj.visible(obj.altitude, obj.azimuth)) continue;
      final p = center + proj.project(obj.altitude, obj.azimuth);
      if (!_onScreen(p, size)) continue;

      final isSun = obj.object.kind == SkyObjectKind.sun;
      final isMoon = obj.object.kind == SkyObjectKind.moon;
      final isPlanet = obj.object.kind == SkyObjectKind.planet;

      if (isSun && !night) {
        _paintLuminary(canvas, p, size.width * 0.055, glow: size.width * 0.35);
      } else if (isMoon && night) {
        _paintMoon(canvas, p, size.width * 0.04);
      } else if (isPlanet) {
        final r = 2.0 + obj.object.brightness() * 2.5;
        canvas.drawCircle(
          p, r,
          Paint()..color = _planetColor(obj.object)
              .withValues(alpha: obj.object.brightness() * 0.9),
        );
        if (obj.object.magnitude < -1) {
          canvas.drawCircle(
            p.translate(-r * 0.35, -r * 0.3), r * 0.45,
            Paint()..color = Colors.white.withValues(alpha: 0.5),
          );
        }
      } else {
        final r = 0.45 + obj.object.brightness() * 1.4;
        final twinkle = 0.6 + 0.4 * math.sin(obj.object.magnitude * 1.3 + rnd.nextDouble() * 6);
        canvas.drawCircle(
          p, r,
          Paint()
            ..color = Colors.white.withValues(
              alpha: obj.object.brightness() * twinkle * 0.9),
        );
      }
    }
  }

  bool _onScreen(Offset p, Size size) =>
      p.dx >= -20 && p.dx <= size.width + 20 &&
      p.dy >= -20 && p.dy <= size.height + 20;

  Color _horizonColor() {
    final c = weather.cloudCover;
    final dust = weather.dust ?? 0;
    final grey = clamp01((c - 60) / 40);
    final dusty = clamp01(dust / 150);
    return Color.lerp(
      const Color(0xFFBFE0F2), const Color(0xFFE8C98A), dusty * 0.5 + grey * 0.4)!;
  }

  Color _planetColor(SkyObject o) {
    switch (o.color.value) {
      case 0xFFA8A8A8: return const Color(0xFFA8A8A8);
      case 0xFFFFE39E: return const Color(0xFFFFE39E);
      case 0xFFFF9E6B: return const Color(0xFFFF9E6B);
      case 0xFFD2B48C: return const Color(0xFFD2B48C);
      default: return const Color(0xFFEAD7A0);
    }
  }

  void _paintLuminary(Canvas canvas, Offset p, double r, {double glow = 60}) {
    canvas.drawCircle(
      p, glow,
      Paint()..shader = ui.Gradient.radial(
        p, glow,
        [const Color(0xFFFFF3D0).withValues(alpha: 0.45),
         const Color(0xFFFFF3D0).withValues(alpha: 0.0)],
      ),
    );
    canvas.drawCircle(p, r, Paint()..color = const Color(0xFFFFF3D0));
  }

  void _paintMoon(Canvas canvas, Offset p, double r) {
    canvas.drawCircle(
      p, r * 4,
      Paint()..shader = ui.Gradient.radial(
        p, r * 4,
        [const Color(0xFFF2F6FF).withValues(alpha: 0.30),
         const Color(0xFFF2F6FF).withValues(alpha: 0.0)],
      ),
    );
    canvas.drawCircle(p, r, Paint()..color = const Color(0xFFF2F6FF));
  }

  @override
  bool shouldRepaint(covariant _DomePainter old) =>
      old.sky != sky || old.proj != proj || old.weather != weather ||
      old.nightVision != nightVision || old.night != night;
}

class _CompassRose extends StatelessWidget {
  final double centerAz;
  const _CompassRose({required this.centerAz});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    const points = [('N', 0.0), ('E', 90.0), ('S', 180.0), ('W', 270.0)];
    return Stack(
      children: points.map((e) {
        final d = norm180(e.$2 - centerAz).abs();
        final show = d < 100;
        final alpha = (1 - d / 100).clamp(0.0, 1.0);
        return Positioned(
          left: 14 + (norm180(e.$2 - centerAz) / 360) * (width - 28),
          top: 4,
          child: Opacity(
            opacity: show ? alpha : 0.0,
            child: Text(
              e.$1,
              style: TextStyle(
                color: CirraTheme.inkFaint.withValues(alpha: alpha),
                fontSize: 11, fontWeight: FontWeight.w500,
                letterSpacing: 0.8,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _FollowToggle extends StatelessWidget {
  final bool active;
  final ValueChanged<bool> onChanged;
  const _FollowToggle({required this.active, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!active),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: (active ? CirraTheme.accent : Colors.black)
              .withValues(alpha: active ? 0.85 : 0.45),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: CirraTheme.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? Icons.location_on_rounded : Icons.location_off_rounded,
              size: 14,
              color: active ? Colors.black : CirraTheme.inkSoft,
            ),
            const SizedBox(width: 6),
            Text(
              active ? 'Follow phone' : 'Follow',
              style: TextStyle(
                color: active ? Colors.black : CirraTheme.inkSoft,
                fontSize: 11, fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScrubberBar extends StatefulWidget {
  final double hours;
  final ValueChanged<double> onChanged;
  final VoidCallback onRelease;
  final String label;
  const _ScrubberBar({
    required this.hours, required this.onChanged,
    required this.onRelease, required this.label,
  });

  @override
  State<_ScrubberBar> createState() => _ScrubberBarState();
}

class _ScrubberBarState extends State<_ScrubberBar> {
  bool _dragging = false;
  @override
  Widget build(BuildContext context) {
    final progress = (widget.hours / 24).clamp(0.0, 1.0);
    return SizedBox(
      height: 40,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          void update(double dx) {
            final p = (dx / w).clamp(0.0, 1.0);
            widget.onChanged(p * 24);
          }
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (d) {
              setState(() => _dragging = true);
              update(d.localPosition.dx);
            },
            onHorizontalDragUpdate: (d) => update(d.localPosition.dx),
            onHorizontalDragEnd: (_) {
              setState(() => _dragging = false);
              widget.onRelease();
            },
            onHorizontalDragCancel: () {
              setState(() => _dragging = false);
              widget.onRelease();
            },
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(height: 1.5,
                  decoration: BoxDecoration(color: CirraTheme.inkGhost, borderRadius: BorderRadius.circular(1))),
                Container(height: 1.5, width: w * progress,
                  decoration: BoxDecoration(color: CirraTheme.inkSoft, borderRadius: BorderRadius.circular(1))),
                Positioned(
                  left: (w * progress - 5).clamp(0.0, w - 10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: _dragging ? 11 : 8, height: _dragging ? 11 : 8,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: CirraTheme.ink),
                  ),
                ),
                if (_dragging || widget.hours > 0.15)
                  Positioned(right: 0, top: 0,
                    child: Text(widget.label,
                      style: CirraTheme.metaStyle.copyWith(fontSize: 11, color: CirraTheme.inkSoft))),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  final SkyHit hit;
  const _DetailCard({required this.hit});

  @override
  Widget build(BuildContext context) {
    final o = hit.object;
    return Positioned(
      left: 16, right: 16, bottom: 120,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xCC0E1A28),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CirraTheme.glassBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_iconFor(o), size: 18, color: CirraTheme.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    o.name,
                    style: const TextStyle(
                      color: CirraTheme.ink, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${o.magnitude.toStringAsFixed(1)}',
                  style: TextStyle(color: CirraTheme.inkFaint, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${compassPoint(hit.azimuth)} · ${hit.altitude.toStringAsFixed(0)}°',
              style: CirraTheme.metaStyle.copyWith(
                fontSize: 12, color: CirraTheme.inkSoft),
            ),
            const SizedBox(height: 10),
            const Text(
              'Tap again to close',
              style: TextStyle(
                color: CirraTheme.inkFaint, fontSize: 10, fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(SkyObject o) {
    switch (o.kind) {
      case SkyObjectKind.sun: return Icons.wb_sunny_rounded;
      case SkyObjectKind.moon: return Icons.nights_stay_rounded;
      case SkyObjectKind.planet: return Icons.circle_rounded;
      case SkyObjectKind.star: return Icons.star_rounded;
      case SkyObjectKind.constellation: return Icons.auto_awesome_rounded;
    }
  }
}

/// Full-screen explorer page with a close button + night vision toggle.
class SkyExplorerPage extends StatefulWidget {
  final WeatherBundle bundle;
  final SkyWeather weather;
  const SkyExplorerPage({super.key, required this.bundle, required this.weather});

  @override
  State<SkyExplorerPage> createState() => _SkyExplorerPageState();
}

class _SkyExplorerPageState extends State<SkyExplorerPage> {
  bool _nightVision = false;
  bool _constellationLabels = true;
  bool _constellationArt = true;
  SkyMode _mode = SkyMode.explore;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CirraTheme.bg,
      body: Stack(
        children: [
          SkyExplorer(
            bundle: widget.bundle,
            weather: widget.weather,
            nightVision: _nightVision,
            constellationLabels: _constellationLabels,
            constellationArt: _constellationArt,
            mode: _mode,
            onModeChanged: (m) => setState(() => _mode = m),
          ),
          // Close + controls top-left.
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 8,
            child: _CloseButton(onTap: () => Navigator.of(context).pop()),
          ),
          // Controls top-left below close.
          Positioned(
            top: MediaQuery.paddingOf(context).top + 56,
            left: 8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ToggleChip(
                  label: 'Night vision',
                  value: _nightVision,
                  onChanged: (v) => setState(() => _nightVision = v),
                ),
                const SizedBox(height: 8),
                _ToggleChip(
                  label: 'Constellations',
                  value: _constellationLabels,
                  onChanged: (v) => setState(() => _constellationLabels = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  final VoidCallback onTap;
  const _CloseButton({required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: CirraTheme.glassBorder),
        ),
        child: const Icon(Icons.close_rounded, size: 20, color: CirraTheme.ink),
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _ToggleChip({
    required this.label, required this.value, required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: (value ? CirraTheme.accent : Colors.black)
              .withValues(alpha: value ? 0.85 : 0.45),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CirraTheme.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              value ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 14,
              color: value ? Colors.black : CirraTheme.inkSoft,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: value ? Colors.black : CirraTheme.inkSoft,
                fontSize: 11, fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

