import 'package:flutter/material.dart';

import '../theme.dart';

/// A thin line under the temperature. Drag it and the atmosphere morphs
/// through the next 24 hours; release and it eases back to now.
class Scrubber extends StatefulWidget {
  final double hours; // 0..24
  final ValueChanged<double> onChanged;
  final VoidCallback onRelease;
  final String label;

  const Scrubber({
    super.key,
    required this.hours,
    required this.onChanged,
    required this.onRelease,
    required this.label,
  });

  @override
  State<Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends State<Scrubber> {
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final progress = (widget.hours / 24).clamp(0.0, 1.0);

    return SizedBox(
      width: 210,
      height: 34,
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
                // Track.
                Container(
                  height: 1.5,
                  decoration: BoxDecoration(
                    color: CirraTheme.inkGhost,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                // Filled portion.
                Container(
                  height: 1.5,
                  width: w * progress,
                  decoration: BoxDecoration(
                    color: CirraTheme.inkSoft,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                // Thumb.
                Positioned(
                  left: (w * progress - 5).clamp(0.0, w - 10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: _dragging ? 11 : 8,
                    height: _dragging ? 11 : 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: CirraTheme.ink,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
                // Time label, only while scrubbing.
                if (_dragging || widget.hours > 0.15)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Text(
                      widget.label,
                      style: CirraTheme.metaStyle.copyWith(
                        fontSize: 11,
                        color: CirraTheme.inkSoft,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
