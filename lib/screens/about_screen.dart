import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../theme.dart';

/// Attribution is required: Open-Meteo data is CC BY 4.0.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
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
    return Scaffold(
      backgroundColor: CirraTheme.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'About',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
        iconTheme: const IconThemeData(color: CirraTheme.inkSoft),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 40),
        children: [
          const SizedBox(height: 8),
          const Text(
            'Cirra',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w200,
              letterSpacing: -1,
              color: CirraTheme.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'A weather app that is mostly sky.',
            style: CirraTheme.sheetLabel.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 34),

          const _Heading('DATA'),
          const _Body(
            'Weather and air quality come from Open-Meteo. Their data is '
            'published under the Creative Commons Attribution 4.0 licence '
            '(CC BY 4.0), which is why this page exists.',
          ),
          const SizedBox(height: 10),
          const _Link(url: 'https://open-meteo.com/'),
          const SizedBox(height: 6),
          const _Link(url: 'https://creativecommons.org/licenses/by/4.0/'),

          const SizedBox(height: 30),
          const _Heading('PRIVACY'),
          const _Body(
            'Your location is used for one thing: asking Open-Meteo for the '
            'weather where you are. It is not stored on any server, not sent '
            'anywhere else, and not shared with anyone. Cirra has no accounts, '
            'no analytics and no tracking.',
          ),
          const SizedBox(height: 10),
          const _Body(
            'The last forecast is saved on your phone so the app opens '
            'instantly and still works offline. Clearing the app data removes '
            'it.',
          ),

          const SizedBox(height: 30),
          const _Heading('PERMISSIONS'),
          const _Body(
            'Location (optional) \u2014 to find your city. If you decline, you '
            'can search for a city instead and everything still works.',
          ),
          const SizedBox(height: 6),
          const _Body('Internet \u2014 to fetch the forecast.'),

          const SizedBox(height: 30),
          const _Heading('NASA'),
          const _Body(
            'Nearby natural events (dust, wildfire, storm) come from NASA '
            'EONET, and space-weather notes come from NASA DONKI. Both are '
            'keyless, public NASA services. Attribution: NASA GSFC.',
          ),
          const SizedBox(height: 10),
          const _Link(url: 'https://eonet.gsfc.nasa.gov/'),
          const SizedBox(height: 6),
          const _Link(url: 'https://api.donki.nasa.gov/'),

          const SizedBox(height: 30),
          const _Heading('OPEN SOURCE'),
          const _Body(
            'Cirra is built with Flutter and a handful of open-source '
            'packages. Tap below for the full list of licences.',
          ),
          const SizedBox(height: 12),
          _Button(
            label: 'Open-source licences',
            icon: Icons.description_outlined,
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Cirra',
              applicationVersion: _version,
              applicationLegalese:
                  'Weather data \u00a9 Open-Meteo contributors, CC BY 4.0.',
            ),
          ),

          const SizedBox(height: 40),
          Center(
            child: Text(
              _version == null ? 'Cirra' : 'Version $_version',
              style: CirraTheme.sheetLabel.copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text, style: CirraTheme.sheetTitle.copyWith(fontSize: 11)),
    );
  }
}

class _Body extends StatelessWidget {
  final String text;
  const _Body(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: CirraTheme.sheetLabel.copyWith(
        fontSize: 13,
        height: 1.55,
        color: CirraTheme.inkSoft,
        letterSpacing: 0,
      ),
    );
  }
}

class _Link extends StatelessWidget {
  final String url;
  const _Link({required this.url});

  @override
  Widget build(BuildContext context) {
    // Shown as selectable text rather than a tappable link: no url_launcher
    // dependency, and the address is readable and copyable as-is.
    return Row(
      children: [
        const Icon(Icons.link_rounded, size: 13, color: CirraTheme.inkFaint),
        const SizedBox(width: 6),
        Expanded(
          child: SelectableText(
            url,
            style: CirraTheme.sheetLabel.copyWith(
              fontSize: 12,
              color: CirraTheme.accent.withValues(alpha: 0.85),
            ),
          ),
        ),
      ],
    );
  }
}

class _Button extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _Button({
    required this.label,
    required this.icon,
    required this.onTap,
  });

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
                style: const TextStyle(
                  color: CirraTheme.ink,
                  fontSize: 13.5,
                ),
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
