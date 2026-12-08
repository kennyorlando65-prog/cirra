import 'package:flutter/material.dart';

/// Cirra's visual language: white ink on a living sky, one accent, no chrome.
class CirraTheme {
  static const bg = Color(0xFF0B1B2B);
  static const ink = Color(0xFFFFFFFF);
  static const inkSoft = Color(0xCCFFFFFF);
  static const inkFaint = Color(0x80FFFFFF);
  static const inkGhost = Color(0x4DFFFFFF);
  static const accent = Color(0xFFFFD79A);
  static const glass = Color(0x14FFFFFF);
  static const glassStrong = Color(0x1FFFFFFF);
  static const glassBorder = Color(0x24FFFFFF);

  /// A soft shadow keeps white text readable over a bright midday sky.
  static const List<Shadow> textShadow = [
    Shadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 2)),
  ];

  static const tempStyle = TextStyle(
    fontSize: 128,
    fontWeight: FontWeight.w200,
    height: 0.9,
    letterSpacing: -7,
    color: ink,
    shadows: textShadow,
  );

  static const headlineStyle = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w400,
    height: 1.35,
    letterSpacing: -0.2,
    color: ink,
    shadows: textShadow,
  );

  static const placeStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    color: inkSoft,
    shadows: textShadow,
  );

  static const metaStyle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
    color: inkFaint,
    shadows: textShadow,
  );

  static const sheetTitle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.4,
    color: inkFaint,
  );

  static const sheetValue = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w300,
    letterSpacing: -0.8,
    color: ink,
  );

  static const sheetLabel = TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.6,
    color: inkFaint,
  );

  static ThemeData build() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        surface: bg,
        onSurface: ink,
      ),
      splashFactory: InkSparkle.splashFactory,
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    );
  }
}
