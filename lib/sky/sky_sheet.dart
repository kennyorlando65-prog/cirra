import 'package:flutter/material.dart';

import '../data/nasa.dart';
import '../models/weather.dart';
import '../screens/sheets.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/headline.dart';
import '../sky/celestial.dart';
import '../sky/sky_explorer.dart';

/// The Sky sheet: stargazing verdict, visible bodies, NASA notes, open sky.
class SkySheet extends StatefulWidget {
  final WeatherBundle bundle;
  final HarmattanVerdict harmattan;

  const SkySheet({
    super.key,
    required this.bundle,
    required this.harmattan,
  });

  @override
  State<SkySheet> createState() => _SkySheetState();
}

class _SkySheetState extends State<SkySheet> {
  List<EonetEvent> _eonet = const [];
  List<DonkiNotification> _donki = const [];
  bool _loadingNasa = false;

  @override
  void initState() {
    super.initState();
    _loadNasa();
  }

  Future<void> _loadNasa() async {
    setState(() => _loadingNasa = true);
    final b = widget.bundle;
    final eonet = EonetClient().nearby(
      latitude: b.latitude, longitude: b.longitude, radiusKm: 400,
    );
    final donki = DonkiClient().recent();
    final results = await Future.wait([eonet, donki]);
    if (!mounted) return;
    setState(() {
      _eonet = results[0] as List<EonetEvent>;
      _donki = results[1] as List<DonkiNotification>;
      _loadingNasa = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final nowUtc = DateTime.now().toUtc();
    final hour = widget.bundle.hourAt(nowUtc);
    final cloud = hour?.cloudCover ?? widget.bundle.current.cloudCover;
    final dust = widget.bundle.air.dust;
    final vis = hour?.visibilityM ?? 24000;

    final verdict = stargazingVerdict(
      cloudCover: cloud, dust: dust, visibilityM: vis,
      moonIllumination: _moonIllumination(nowUtc),
    );

    final bodies = visibleBodies(
      atUtc: nowUtc,
      latitude: widget.bundle.latitude,
      longitude: widget.bundle.longitude,
    );

    final nasaNote = _nasaNote();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SheetHeader('SKY'),
        const SizedBox(height: 16),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Stargazing verdict card.
                _VerdictCard(verdict: verdict),
                const SizedBox(height: 20),

                // NASA note (space weather / nearby events).
                if (nasaNote != null) ...[
                  _NasaNoteCard(note: nasaNote),
                  const SizedBox(height: 20),
                ],

                // "Visible tonight" list.
                const SizedBox(height: 6),
                Text('VISIBLE TONIGHT', style: CirraTheme.sheetTitle),
                const SizedBox(height: 12),
                if (bodies.isEmpty)
                  Text(
                    'No bright planets or the Moon above the horizon right now.',
                    style: CirraTheme.sheetLabel.copyWith(
                      color: CirraTheme.inkFaint, fontSize: 12.5),
                  )
                else
                  ...bodies.map((b) => _BodyRow(body: b, bundle: widget.bundle)).toList(),

                const SizedBox(height: 24),

                // Open the full-screen explorer.
                _Button(
                  label: 'Open full sky',
                  icon: Icons.explore_rounded,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SkyExplorerPage(
                        bundle: widget.bundle,
                        weather: SkyWeather(
                          cloudCover: cloud, dust: dust, visibilityM: vis,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
              ],
            ),
          ),
        ),
      ],
    );
  }

  double _moonIllumination(DateTime utc) {
    final p = moonPosition(utc);
    return p.illumination;
  }

  NasaNote? _nasaNote() {
    final space = _donki.isNotEmpty;
    final events = _eonet.isNotEmpty;
    if (!space && !events) return null;

    final parts = <String>[];
    if (space) {
      final latest = _donki.first;
      parts.add('NASA space weather: ${latest.title}');
    }
    if (events) {
      final nearby = _eonet.take(2).map((e) => e.title).join(', ');
      parts.add('Nearby: $nearby');
    }
    return NasaNote(
      text: parts.join(' · '),
      color: 0xFF9CC8F0,
    );
  }
}

class _VerdictCard extends StatelessWidget {
  final StargazingVerdict verdict;
  const _VerdictCard({required this.verdict});

  @override
  Widget build(BuildContext context) {
    final color = verdict.color;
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
              Icon(verdict.icon, size: 16, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  verdict.title,
                  style: CirraTheme.sheetLabel.copyWith(
                    fontSize: 12.5, color: color, letterSpacing: 0.4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            verdict.body,
            style: CirraTheme.sheetLabel.copyWith(
              fontSize: 12.5, height: 1.45, color: CirraTheme.inkSoft),
          ),
          const SizedBox(height: 12),
          if (verdict.signals.isNotEmpty) ...[
            Text('SIGNALS', style: CirraTheme.sheetLabel),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7, runSpacing: 7,
              children: verdict.signals
                  .map((s) => _Chip(text: s))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _BodyRow extends StatelessWidget {
  final VisibleBody body;
  final WeatherBundle bundle;
  const _BodyRow({required this.body, required this.bundle});

  @override
  Widget build(BuildContext context) {
    final p = body.position;
    final obj = body.object;
    final isMoon = obj.kind == SkyObjectKind.moon;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CirraTheme.glass,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CirraTheme.glassBorder),
      ),
      child: Row(
        children: [
          Icon(_iconFor(obj), size: 17,
              color: isMoon ? const Color(0xFFF2F6FF) : CirraTheme.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  obj.name,
                  style: const TextStyle(
                    color: CirraTheme.ink, fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '${compassPoint(p.azimuth)} · ${p.altitude.toStringAsFixed(0)}° · mag ${obj.magnitude.toStringAsFixed(1)}',
                  style: CirraTheme.sheetLabel.copyWith(
                    fontSize: 11, color: CirraTheme.inkFaint),
                ),
              ],
            ),
          ),
          if (body.rise != null || body.set != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (body.rise != null)
                  Text(
                    'Rises ${timeLabel(bundle.local(body.rise!))}',
                    style: CirraTheme.sheetLabel.copyWith(
                      fontSize: 11, color: CirraTheme.inkSoft),
                  ),
                if (body.set != null)
                  Text(
                    'Sets ${timeLabel(bundle.local(body.set!))}',
                    style: CirraTheme.sheetLabel.copyWith(
                      fontSize: 11, color: CirraTheme.inkFaint),
                  ),
              ],
            ),
        ],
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

class _Button extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _Button({required this.label, required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: CirraTheme.glass,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: CirraTheme.glassBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: CirraTheme.inkSoft),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: CirraTheme.ink, fontSize: 13.5),
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                size: 18, color: CirraTheme.inkFaint),
          ],
        ),
      ),
    );
  }
}

/// NASA note card shown in the Sky sheet.
class _NasaNoteCard extends StatelessWidget {
  final NasaNote note;
  const _NasaNoteCard({required this.note});

  @override
  Widget build(BuildContext context) {
    final color = Color(note.color);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.public_rounded, size: 16, color: const Color(0xFF9CC8F0)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              note.text,
              style: CirraTheme.sheetLabel.copyWith(
                fontSize: 12, color: CirraTheme.inkSoft, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Stargazing verdict computed from real weather.
class StargazingVerdict {
  final String title;
  final String body;
  final Color color;
  final IconData icon;
  final List<String> signals;
  const StargazingVerdict({
    required this.title, required this.body, required this.color,
    required this.icon, required this.signals,
  });
}

/// How good is tonight for stargazing?
StargazingVerdict stargazingVerdict({
  required double cloudCover,
  double? dust,
  double? visibilityM,
  double moonIllumination = 0.5,
}) {
  final signals = <String>[];
  var score = 0;

  if (cloudCover <= 15) {
    score += 4;
    signals.add('clear skies');
  } else if (cloudCover <= 40) {
    score += 2;
    signals.add('some clouds');
  } else if (cloudCover <= 70) {
    signals.add('cloudy');
  } else {
    score -= 2;
    signals.add('overcast');
  }

  final d = dust ?? 0;
  if (d >= 120) {
    score -= 2;
    signals.add('heavy haze');
  } else if (d >= 55) {
    score -= 1;
    signals.add('hazy');
  }

  final vis = visibilityM ?? 24000;
  if (vis < 5000) {
    score -= 2;
    signals.add('low visibility');
  } else if (vis < 10000) {
    score -= 1;
    signals.add('reduced visibility');
  }

  if (moonIllumination > 0.75) {
    score -= 1;
    signals.add('bright moon');
  } else if (moonIllumination < 0.3) {
    score += 1;
    signals.add('dark moon');
  }

  if (score >= 5) {
    return StargazingVerdict(
      title: 'Stargazing: excellent',
      body: 'Clear and dark — the planets and bright stars should be easy to spot.',
      color: const Color(0xFF8FC7F0),
      icon: Icons.star_rounded,
      signals: signals,
    );
  }
  if (score >= 2) {
    return StargazingVerdict(
      title: 'Stargazing: good',
      body: 'Fairly clear. Bright planets and the Moon will show through.',
      color: const Color(0xFF9CC8F0),
      icon: Icons.nightlight_round,
      signals: signals,
    );
  }
  if (score >= -1) {
    return StargazingVerdict(
      title: 'Stargazing: fair',
      body: 'Clouds or haze may get in the way — try again later tonight.',
      color: const Color(0xFFE8B96A),
      icon: Icons.wb_twilight_rounded,
      signals: signals,
    );
  }
  return StargazingVerdict(
    title: 'Stargazing: poor',
    body: 'Not tonight — cloud cover or haze will block the view.',
    color: const Color(0xFFC9A46A),
    icon: Icons.cloud,
    signals: signals,
  );
}
