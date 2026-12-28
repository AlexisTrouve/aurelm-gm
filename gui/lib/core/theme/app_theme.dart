import 'package:flutter/material.dart';

import 'grimoire_palette.dart';

/// Font families bundled in `assets/fonts/` (see pubspec `fonts:`).
abstract final class GrimoireFonts {
  /// Serif for titles — the "engraved" grimoire voice.
  static const String serif = 'CormorantGaramond';

  /// Sans for body text — legible at small sizes where Cormorant's low x-height
  /// is not.
  static const String sans = 'Inter';

  /// Cormorant defaults to old-style figures, where "T1" reads as "Tı"; turn
  /// numbers and other figures set in the serif use lining figures instead.
  static const List<FontFeature> liningFigures = [FontFeature.liningFigures()];
}

/// App themes — the grimoire look (dark) and its parchment counterpart (light).
///
/// HOW: one builder takes a hand-written [ColorScheme] from [GrimoireColors] and
/// layers the typography split (serif display/headline/titleLarge, sans for the
/// rest) plus component themes that kill Material's rounded-pastel defaults: square-
/// ish corners, gold outlines, transparent app bars over the grimoire background.
class AppTheme {
  static final ThemeData darkTheme = _build(_darkScheme);
  static final ThemeData lightTheme = _build(_lightScheme);

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: GrimoireColors.gold,
    onPrimary: GrimoireColors.abyss,
    primaryContainer: GrimoireColors.goldShadow,
    onPrimaryContainer: GrimoireColors.goldBright,
    secondary: Color(0xFFB08D57),
    onSecondary: GrimoireColors.abyss,
    secondaryContainer: Color(0xFF3B2F20),
    onSecondaryContainer: Color(0xFFE6CFA4),
    tertiary: GrimoireColors.waxGreen,
    onTertiary: GrimoireColors.abyss,
    tertiaryContainer: Color(0xFF2C3A24),
    onTertiaryContainer: Color(0xFFCFE3BF),
    error: GrimoireColors.waxRed,
    onError: GrimoireColors.parchmentPale,
    errorContainer: Color(0xFF4A1E18),
    onErrorContainer: Color(0xFFF3C2B8),
    surface: GrimoireColors.charcoal,
    onSurface: GrimoireColors.inkLight,
    onSurfaceVariant: GrimoireColors.inkMuted,
    surfaceContainerLowest: GrimoireColors.abyss,
    surfaceContainerLow: Color(0xFF1B1611),
    surfaceContainer: GrimoireColors.charcoalRaised,
    surfaceContainerHigh: GrimoireColors.charcoalHigh,
    surfaceContainerHighest: GrimoireColors.charcoalHighest,
    outline: GrimoireColors.goldDim,
    outlineVariant: Color(0xFF3D3226),
    inverseSurface: GrimoireColors.parchmentLight,
    onInverseSurface: GrimoireColors.inkDark,
    inversePrimary: Color(0xFF7A5A1E),
    shadow: Colors.black,
    scrim: Colors.black,
  );

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF7A5A1E),
    onPrimary: GrimoireColors.parchmentPale,
    primaryContainer: Color(0xFFE9D3A0),
    onPrimaryContainer: Color(0xFF3A2A0C),
    secondary: Color(0xFF8A6A3C),
    onSecondary: GrimoireColors.parchmentPale,
    secondaryContainer: Color(0xFFE6D5B4),
    onSecondaryContainer: Color(0xFF3B2A14),
    tertiary: Color(0xFF4F6B3E),
    onTertiary: GrimoireColors.parchmentPale,
    tertiaryContainer: Color(0xFFD4E3C4),
    onTertiaryContainer: Color(0xFF1E2C14),
    error: Color(0xFF9A3326),
    onError: GrimoireColors.parchmentPale,
    errorContainer: Color(0xFFF3D2C8),
    onErrorContainer: Color(0xFF3D0F08),
    surface: GrimoireColors.parchmentPale,
    onSurface: GrimoireColors.inkDark,
    onSurfaceVariant: Color(0xFF5C4A33),
    surfaceContainerLowest: Color(0xFFFBF5E8),
    surfaceContainerLow: Color(0xFFF2E7CF),
    surfaceContainer: Color(0xFFEDE0C4),
    surfaceContainerHigh: Color(0xFFE7D8B8),
    surfaceContainerHighest: Color(0xFFE0CFAB),
    outline: Color(0xFF9C7D45),
    outlineVariant: Color(0xFFD3BF95),
    inverseSurface: GrimoireColors.charcoal,
    onInverseSurface: GrimoireColors.inkLight,
    inversePrimary: GrimoireColors.gold,
    shadow: Colors.black,
    scrim: Colors.black,
  );

  static ThemeData _build(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      fontFamily: GrimoireFonts.sans,
    );
    final text = _textTheme(base.textTheme, scheme);
    final corner = BorderRadius.circular(6);

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text,
      primaryTextTheme: text,
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
      appBarTheme: AppBarTheme(
        // Transparent so the screens' own background (grimoire panel or texture)
        // shows through the bar instead of a flat Material strip.
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.primary),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: corner,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: corner,
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: corner,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: corner,
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: corner,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: corner),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(borderRadius: corner),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: corner,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(4),
        ),
        textStyle: TextStyle(color: scheme.onInverseSurface, fontSize: 12),
      ),
    );
  }

  /// Serif for the "engraved" levels (display, headline, titleLarge), sans for
  /// everything read in quantity. Cormorant runs small for its point size, hence
  /// the slightly larger sizes than Material's defaults.
  static TextTheme _textTheme(TextTheme base, ColorScheme scheme) {
    TextStyle serif(TextStyle? s, double size) => (s ?? const TextStyle()).copyWith(
          fontFamily: GrimoireFonts.serif,
          fontWeight: FontWeight.w600,
          fontSize: size,
          height: 1.15,
          color: scheme.onSurface,
          fontFeatures: GrimoireFonts.liningFigures,
        );
    return base
        .apply(
          fontFamily: GrimoireFonts.sans,
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        )
        .copyWith(
          displayLarge: serif(base.displayLarge, 60),
          displayMedium: serif(base.displayMedium, 48),
          displaySmall: serif(base.displaySmall, 38),
          headlineLarge: serif(base.headlineLarge, 34),
          headlineMedium: serif(base.headlineMedium, 30),
          headlineSmall: serif(base.headlineSmall, 26),
          titleLarge: serif(base.titleLarge, 25),
        );
  }
}
