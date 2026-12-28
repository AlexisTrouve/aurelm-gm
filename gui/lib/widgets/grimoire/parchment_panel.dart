import 'package:flutter/material.dart';

import '../../core/theme/grimoire_palette.dart';
import 'grimoire_frame.dart';

/// Visual weight of a [ParchmentPanel].
enum ParchmentStyle {
  /// Opaque dark parchment sheet (detail panel, home cards).
  sheet,

  /// Translucent dark glass, for panels floating over the map (mock-up 3).
  glass,
}

/// A parchment sheet framed by gold filets — the grimoire's base container.
///
/// WHAT: background (parchment gradient or translucent glass), drop shadow, and the
/// [GrimoireFramePainter] frame drawn ON TOP of the content's padding area.
/// WHY one widget: every grimoire surface (detail panel, civ card, floating map
/// legend) must share the same paper and frame, otherwise the redesign fragments
/// back into ad-hoc Cards.
/// HOW: in the light theme the sheet switches to pale parchment so the panel keeps
/// reading as paper; the gold frame is the same in both.
class ParchmentPanel extends StatelessWidget {
  const ParchmentPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 20, 22, 20),
    this.style = ParchmentStyle.sheet,
    this.framed = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final ParchmentStyle style;

  /// Draw the gold double filet. Small cards may opt out and keep only the paper.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final decoration = switch (style) {
      ParchmentStyle.glass => BoxDecoration(
          color: GrimoireColors.glass,
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18)],
        ),
      ParchmentStyle.sheet => BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.3, -0.6),
            radius: 1.4,
            colors: dark
                ? const [GrimoireColors.parchmentDark, GrimoireColors.parchmentDeep]
                : const [GrimoireColors.parchmentPale, GrimoireColors.parchmentLight],
          ),
          borderRadius: BorderRadius.circular(3),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 6)),
          ],
        ),
    };

    final content = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: decoration,
      child: framed
          ? CustomPaint(
              foregroundPainter: const GrimoireFramePainter(),
              child: content,
            )
          : content,
    );
  }
}
