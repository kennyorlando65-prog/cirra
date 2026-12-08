import 'package:flutter/material.dart';

import 'wmo.dart';

/// A glyph for a WMO code. Deliberately simple line icons — the sky does the
/// heavy lifting, these are just signposts.
IconData wmoIcon(int code, {bool isDay = true}) {
  if (Wmo.isSnow(code)) return Icons.ac_unit_rounded;
  if (code >= 95) return Icons.thunderstorm_rounded;
  if (Wmo.isRain(code)) {
    if (code == 65 || code == 82) return Icons.water_drop_rounded;
    return Icons.grain_rounded;
  }
  if (Wmo.isFog(code)) return Icons.foggy;
  if (Wmo.isOvercast(code)) return Icons.cloud_rounded;
  if (code == 2) return Icons.cloud_queue_rounded;
  if (code == 1) {
    return isDay ? Icons.wb_sunny_outlined : Icons.nightlight_outlined;
  }
  return isDay ? Icons.wb_sunny_rounded : Icons.dark_mode_rounded;
}
