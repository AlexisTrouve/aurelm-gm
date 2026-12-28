import 'package:flutter/material.dart';

/// Grimoire palette — the single source of the app's chrome colours.
///
/// WHAT: warm charcoal backgrounds, dark parchment panels, antique gold rules and
/// ink tones, as in the target mock-ups (dark parchment sheet with gold filets).
/// WHY a dedicated class rather than `ColorScheme.fromSeed`: a seeded scheme drifts
/// towards Material's tonal palette (greys, pastel containers) — exactly the "generic
/// dashboard" look the redesign removes. Every grimoire widget and both themes read
/// from here, so a hue change is one edit.
abstract final class GrimoireColors {
  // --- Backgrounds (warm charcoal, darkest → lightest) ---------------------
  static const Color abyss = Color(0xFF0E0B08);
  static const Color charcoal = Color(0xFF17120E);
  static const Color charcoalRaised = Color(0xFF1F1913);
  static const Color charcoalHigh = Color(0xFF2A2219);
  static const Color charcoalHighest = Color(0xFF33291E);

  // --- Dark parchment (panel paper) ----------------------------------------
  static const Color parchmentDark = Color(0xFF2B2118);
  static const Color parchmentDeep = Color(0xFF1D1610);
  static const Color parchmentLight = Color(0xFFEBDDBE);
  static const Color parchmentPale = Color(0xFFF5ECD7);

  // --- Gold (rules, selection, accents) -------------------------------------
  static const Color gold = Color(0xFFC9A24A);
  static const Color goldBright = Color(0xFFF0CF7A);
  static const Color goldDim = Color(0xFF8A6D33);
  static const Color goldShadow = Color(0xFF4A3A1C);

  // --- Ink (text) -------------------------------------------------------------
  /// Light ink for dark surfaces — warm, never pure white.
  static const Color inkLight = Color(0xFFEADFC8);
  static const Color inkMuted = Color(0xFFB9A88A);
  static const Color inkFaint = Color(0xFF7D6E57);
  /// Dark ink for light parchment.
  static const Color inkDark = Color(0xFF2A1F14);

  // --- Wax / status tones (seals) ---------------------------------------------
  static const Color waxRed = Color(0xFFB4483A);
  static const Color waxGreen = Color(0xFF6E8F5A);
  static const Color waxBlue = Color(0xFF55759A);
  static const Color waxAmber = Color(0xFFC08A3A);

  /// Floating panels laid over the map (translucent dark glass, cf. mock-up 3).
  static const Color glass = Color(0xD9150F0A);
}
