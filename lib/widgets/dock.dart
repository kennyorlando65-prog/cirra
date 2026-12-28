import 'package:flutter/material.dart';

import '../theme.dart';

/// The dock at the bottom of the home screen.
///
/// Tapping an icon opens the matching sheet; tapping the active icon closes it.
class Dock extends StatelessWidget {
  final int? activeIndex;
  final ValueChanged<int> onTap;

  const Dock({super.key, required this.activeIndex, required this.onTap});

  static const _items = <_DockItem>[
    _DockItem(Icons.schedule_rounded, 'Hourly'),
    _DockItem(Icons.calendar_today_rounded, 'Forecast'),
    _DockItem(Icons.air_rounded, 'Air'),
    _DockItem(Icons.telescope_rounded, 'Sky'),
    _DockItem(Icons.tune_rounded, 'Details'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      height: 70,
      decoration: BoxDecoration(
        color: const Color(0xCC0E1A28),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: CirraTheme.glassBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(_items.length, (i) {
          final active = activeIndex == i;
          // Expanded so the dock fits any width — a fixed 66px per button
          // overflowed on very narrow windows (split-screen, small phones).
          return Expanded(
            child: _DockButton(
              icon: _items[i].icon,
              label: _items[i].label,
              active: active,
              onTap: () => onTap(i),
            ),
          );
        }),
      ),
    );
  }
}

class _DockItem {
  final IconData icon;
  final String label;
  const _DockItem(this.icon, this.label);
}

class _DockButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _DockButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 21,
              color: active ? CirraTheme.accent : CirraTheme.inkFaint,
            ),
            const SizedBox(height: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CirraTheme.metaStyle.copyWith(
                  fontSize: 10,
                  color: active ? CirraTheme.accent : CirraTheme.inkFaint,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
