import 'package:flutter/material.dart';

import '../data/location_service.dart';
import '../data/open_meteo.dart';
import '../theme.dart';

/// Manual city search — the fallback when GPS is off or denied.
Future<SavedPlace?> showCitySearch(BuildContext context) {
  return showModalBottomSheet<SavedPlace>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _CitySearchSheet(),
  );
}

class _CitySearchSheet extends StatefulWidget {
  const _CitySearchSheet();

  @override
  State<_CitySearchSheet> createState() => _CitySearchSheetState();
}

class _CitySearchSheetState extends State<_CitySearchSheet> {
  final _api = OpenMeteo();
  final _ctrl = TextEditingController();
  List<Place> _results = const [];
  bool _loading = false;
  String? _error;
  int _seq = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    final mine = ++_seq;
    if (q.trim().length < 2) {
      setState(() {
        _results = const [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.searchPlaces(q);
      if (!mounted || mine != _seq) return;
      setState(() {
        _results = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || mine != _seq) return;
      setState(() {
        _loading = false;
        _error = 'Could not search right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.72,
        decoration: const BoxDecoration(
          color: Color(0xF20E1A28),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: CirraTheme.glassBorder)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: CirraTheme.inkGhost,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                onChanged: _search,
                style: const TextStyle(color: CirraTheme.ink, fontSize: 16),
                decoration: InputDecoration(
                  hintText: 'Search for a city',
                  hintStyle: const TextStyle(color: CirraTheme.inkFaint),
                  prefixIcon: const Icon(Icons.search_rounded,
                      color: CirraTheme.inkFaint, size: 20),
                  filled: true,
                  fillColor: CirraTheme.glass,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(20),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: CirraTheme.inkFaint,
                  ),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _error!,
                  style: CirraTheme.sheetLabel.copyWith(fontSize: 12.5),
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _results.length,
                itemBuilder: (context, i) {
                  final p = _results[i];
                  return ListTile(
                    title: Text(
                      p.name,
                      style: const TextStyle(
                        color: CirraTheme.ink,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: p.subtitle.isEmpty
                        ? null
                        : Text(
                            p.subtitle,
                            style: CirraTheme.sheetLabel.copyWith(
                              fontSize: 11.5,
                            ),
                          ),
                    onTap: () => Navigator.of(context).pop(
                      SavedPlace(
                        name: p.name,
                        latitude: p.latitude,
                        longitude: p.longitude,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
