import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../state.dart';
import '../theme.dart';
import 'about_screen.dart';
import 'city_search.dart';

/// Settings are deliberately tiny: units, city, About.
class SettingsScreen extends StatefulWidget {
  final AppState state;
  const SettingsScreen({super.key, required this.state});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;
  String? _version;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = info.version);
    } catch (_) {
      // Ignore in tests or if package info is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final place = s.place ?? s.weather.place;

    return Scaffold(
      backgroundColor: CirraTheme.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Settings',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
        iconTheme: const IconThemeData(color: CirraTheme.inkSoft),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          const _SectionLabel('UNITS'),
          _Card(
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Temperature',
                    style: TextStyle(color: CirraTheme.ink, fontSize: 14.5),
                  ),
                ),
                _UnitToggle(
                  fahrenheit: s.fahrenheit,
                  onChanged: (v) => s.setFahrenheit(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          const _SectionLabel('LOCATION'),
          _Card(
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    place?.name ?? 'Not set',
                    style: const TextStyle(
                      color: CirraTheme.ink,
                      fontSize: 14.5,
                    ),
                  ),
                  subtitle: Text(
                    place == null
                        ? 'Search for a city to get started'
                        : place.isGps
                            ? 'From your GPS'
                            : 'Chosen by you',
                    style: CirraTheme.sheetLabel.copyWith(fontSize: 11.5),
                  ),
                  trailing: const Icon(Icons.search_rounded,
                      size: 18, color: CirraTheme.inkFaint),
                  onTap: () async {
                    final p = await showCitySearch(context);
                    if (p != null) {
                      await s.setPlace(p);
                      if (mounted) setState(() {});
                    }
                  },
                ),
                const Divider(color: CirraTheme.glassBorder, height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Use my location',
                    style: TextStyle(
                      color: CirraTheme.ink,
                      fontSize: 14.5,
                    ),
                  ),
                  subtitle: Text(
                    'Asks for permission once',
                    style: CirraTheme.sheetLabel.copyWith(fontSize: 11.5),
                  ),
                  trailing: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: CirraTheme.inkFaint,
                          ),
                        )
                      : const Icon(Icons.my_location_rounded,
                          size: 18, color: CirraTheme.inkFaint),
                  onTap: _busy
                      ? null
                      : () async {
                          setState(() => _busy = true);
                          final problem = await s.useGps();
                          if (!mounted) return;
                          setState(() => _busy = false);
                          if (problem != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(problem),
                                backgroundColor: const Color(0xFF1B2A47),
                              ),
                            );
                          }
                        },
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          const _SectionLabel('ABOUT'),
          _Card(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'About Cirra',
                style: TextStyle(color: CirraTheme.ink, fontSize: 14.5),
              ),
              subtitle: Text(
                'Data, privacy, licences',
                style: CirraTheme.sheetLabel.copyWith(fontSize: 11.5),
              ),
              trailing: const Icon(Icons.chevron_right_rounded,
                  size: 20, color: CirraTheme.inkFaint),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AboutScreen()),
              ),
            ),
          ),
          const SizedBox(height: 30),
          Center(
            child: Text(
              _version == null ? 'Cirra' : 'Cirra $_version',
              style: CirraTheme.sheetLabel.copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnitToggle extends StatelessWidget {
  final bool fahrenheit;
  final ValueChanged<bool> onChanged;

  const _UnitToggle({required this.fahrenheit, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: CirraTheme.glass,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _seg('\u00b0C', !fahrenheit, () => onChanged(false)),
          _seg('\u00b0F', fahrenheit, () => onChanged(true)),
        ],
      ),
    );
  }

  Widget _seg(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active ? CirraTheme.accent.withValues(alpha: 0.20) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? CirraTheme.accent : CirraTheme.inkFaint,
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text, style: CirraTheme.sheetTitle.copyWith(fontSize: 11)),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: CirraTheme.glass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CirraTheme.glassBorder),
      ),
      child: child,
    );
  }
}
