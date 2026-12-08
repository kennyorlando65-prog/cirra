import 'package:flutter/material.dart';

import '../theme.dart';

/// Four icons, always visible at the bottom edge. No hamburger.
class Dock extends StatelessWidget {
  final int? activeIndex;
  final ValueChanged<int> onTap;

  const Dock({super.key, required this.activeIndex, required this.onTap});

  static const _items = [
    (icon: Icons.schedule_rounded, label: 'Hourly'),
    (icon: Icons.calendar_month_rounded, label: 'Forecast'),
    (icon: Icons.blur_on_rounded, label: 'Air'),
    (icon: Icons.tune_rounded, label: 'Details'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(31),
          border: Border.all(color: CirraTheme.glassBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(_items.length, (i) {
            final active = activeIndex == i;
            return _DockButton(
              icon: _items[i].icon,
              label: _items[i].label,
              active: active,
              onTap: () => onTap(i),
            );
          }),
        ),
      ),
    );
  }
}

class _DockButton extends StatefulWidget {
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
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      lowerBound: 0,
      upperBound: 1,
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _press() {
    _c.forward(from: 0).then((_) => _c.reverse());
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _press,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            // A quick scale pop plus a glow that fades in.
            final pop = 1 + 0.16 * Curves.easeOut.transform(_c.value);
            final glow = widget.active ? 1.0 : _c.value * 0.6;
            return SizedBox(
              width: 66,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.scale(
                    scale: pop,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            CirraTheme.accent.withValues(alpha: 0.16 * glow),
                        boxShadow: [
                          if (glow > 0.01)
                            BoxShadow(
                              color: CirraTheme.accent
                                  .withValues(alpha: 0.30 * glow),
                              blurRadius: 18 * glow,
                              spreadRadius: 2 * glow,
                            ),
                        ],
                      ),
                      child: Icon(
                        widget.icon,
                        size: 21,
                        color: widget.active
                            ? CirraTheme.accent
                            : CirraTheme.inkSoft,
                      ),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CirraTheme.sheetLabel.copyWith(
                        fontSize: 9.5,
                        letterSpacing: 0.3,
                        color: widget.active
                            ? CirraTheme.accent
                            : CirraTheme.inkFaint,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
