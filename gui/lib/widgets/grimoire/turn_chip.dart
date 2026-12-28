import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/grimoire_palette.dart';

/// Rectangle with pointed ends — the "T14" tag shape of the mock-ups.
///
/// WHY a [ShapeBorder]: it feeds both `Material.shape` (paint + clip) and
/// `InkWell.customBorder` (ripple clipped to the same outline), so the chip is
/// tappable without a square ink splash leaking past the points.
class LozengeBorder extends ShapeBorder {
  const LozengeBorder({this.side = BorderSide.none, this.point = 7});

  final BorderSide side;

  /// Horizontal depth of each pointed end.
  final double point;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  Path _path(Rect r) {
    final p = point.clamp(0.0, r.height / 2);
    return Path()
      ..moveTo(r.left + p, r.top)
      ..lineTo(r.right - p, r.top)
      ..lineTo(r.right, r.center.dy)
      ..lineTo(r.right - p, r.bottom)
      ..lineTo(r.left + p, r.bottom)
      ..lineTo(r.left, r.center.dy)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => LozengeBorder(side: side.scale(t), point: point * t);
}

/// A turn tag: "T14" in a gold-outlined lozenge.
///
/// WHAT: the compact reference to a game turn, used in chronicles, naming
/// histories and the turn ribbon tooltips.
/// HOW: [selected] fills the lozenge with gold (ink text) — the same visual as the
/// highlighted tag in the mock-up's naming history. Without a [turnNumber] only the
/// [label] shows: a naming history holds names whose turn is unknown.
class TurnChip extends StatelessWidget {
  const TurnChip({
    super.key,
    this.turnNumber,
    this.label,
    this.selected = false,
    this.onTap,
  }) : assert(turnNumber != null || label != null);

  final int? turnNumber;

  /// Optional text after the number ("T7 : Havre de Calvèze").
  final String? label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Bright gold on pale parchment is unreadable: the light theme takes dark ink
    // on a light gold wash instead.
    final dark = scheme.brightness == Brightness.dark;
    final fg = selected
        ? GrimoireColors.abyss
        : (dark ? GrimoireColors.goldBright : scheme.onPrimaryContainer);
    final paper = dark
        ? GrimoireColors.goldShadow.withValues(alpha: 0.55)
        : scheme.primaryContainer;
    final rule = dark
        ? (selected ? GrimoireColors.goldBright : GrimoireColors.gold)
        : scheme.primary;
    final shape = LozengeBorder(side: BorderSide(color: rule));
    return Material(
      color: selected ? GrimoireColors.gold : paper,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          child: Text(
            [if (turnNumber != null) 'T$turnNumber', if (label != null) label].join(' : '),
            style: TextStyle(
              fontFamily: GrimoireFonts.serif,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: fg,
              fontFeatures: GrimoireFonts.liningFigures,
            ),
          ),
        ),
      ),
    );
  }
}
