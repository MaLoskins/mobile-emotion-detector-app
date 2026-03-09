// File: lib/core/theme.dart
import 'package:flutter/material.dart';

/// Dark-pastel design system used across the app.
class AppTheme {
  AppTheme._();

  // ── Base palette ──────────────────────────────────────────────────────────
  static const Color bg         = Color(0xFF141420);
  static const Color surface    = Color(0xFF1C1C2E);
  static const Color surfaceAlt = Color(0xFF24243A);
  static const Color border     = Color(0xFF2E2E48);
  static const Color textPrimary   = Color(0xFFE0E0EC);
  static const Color textSecondary = Color(0xFF8888A4);
  static const Color textMuted     = Color(0xFF5C5C78);

  // ── Accent (subtle lavender) ──────────────────────────────────────────────
  static const Color accent     = Color(0xFF9B8EC4);
  static const Color accentDim  = Color(0xFF6E6494);

  // ── Status ────────────────────────────────────────────────────────────────
  static const Color live    = Color(0xFFE07070);
  static const Color stopped = Color(0xFF5C5C78);

  // ── Dynamic label color palette ───────────────────────────────────────────
  //
  // Colours are assigned by index (label position in labels.txt).
  // The palette wraps around if there are more classes than entries.
  static const List<Color> _labelPalette = [
    Color(0xFF9898B0), // neutral grey-lavender
    Color(0xFFD4A76A), // warm amber
    Color(0xFF6EC5B8), // sage teal
    Color(0xFF7098C4), // muted blue
    Color(0xFFCC7070), // dusty rose
    Color(0xFF7AAE7A), // soft green
    Color(0xFF9B7EC8), // lavender
    Color(0xFFCCA070), // warm peach
    Color(0xFF70B0CC), // sky blue
    Color(0xFFCC9BBF), // mauve
  ];

  /// Returns a consistent colour for the label at [index].
  static Color labelColor(int index) =>
      _labelPalette[index % _labelPalette.length];

  // ── Shared decorations ────────────────────────────────────────────────────
  static BoxDecoration card({double radius = 16}) => BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border, width: 0.5),
  );

  static ThemeData materialTheme() => ThemeData.dark().copyWith(
    scaffoldBackgroundColor: bg,
    colorScheme: const ColorScheme.dark(
      primary: accent,
      secondary: accentDim,
      surface: surface,
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: accent,
      thumbColor: accent,
      overlayColor: Color(0x269B8EC4),
      inactiveTrackColor: border,
      trackHeight: 2,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
    ),
  );
}
