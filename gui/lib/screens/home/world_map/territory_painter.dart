import 'package:flutter/widgets.dart';

import '../../../core/theme/grimoire_palette.dart';
import '../../../models/map_overlay.dart';
import 'map_placement.dart';
import 'map_view.dart';
import 'smooth_frontier.dart';

/// Area of one civilisation, in image pixels.
typedef TerritoryOutline = ({Color color, Path path});

/// Inks telling neighbouring territories apart, in civ order.
const _territoryInks = [
  GrimoireColors.waxRed,
  GrimoireColors.waxBlue,
  GrimoireColors.waxAmber,
  GrimoireColors.waxGreen,
  Color(0xFF8A5A8C), // plum
  Color(0xFF4F8F8B), // verdigris
];

/// The area of each civilisation in [cells], bounded by its smoothed frontier.
List<TerritoryOutline> territoryOutlines(List<TerritoryCell> cells, MapPlacement placement) {
  final frontiers = smoothFrontiers(
    owners: {for (final c in cells) (q: c.q, r: c.r): c.civId},
    grid: placement.grid,
  );
  final civs = frontiers.keys.toList()..sort();
  return [
    for (final (i, civ) in civs.indexed)
      (
        color: _territoryInks[i % _territoryInks.length],
        path: smoothPath([
          for (final loop in frontiers[civ]!) [for (final p in loop) placement.toImage(p)],
        ]),
      ),
  ];
}

/// Draws the frontiers over the map, with a line width that ignores the zoom.
class TerritoryPainter extends CustomPainter {
  TerritoryPainter({required this.outlines, required this.view, required this.transform})
      : super(repaint: transform);

  final List<TerritoryOutline> outlines;
  final MapView view;
  final TransformationController transform;

  @override
  void paint(Canvas canvas, Size size) {
    final zoom = transform.value.getMaxScaleOnAxis();
    final origin = view.toScene(Offset.zero);
    // Image pixel -> scene -> screen.
    canvas
      ..clipRect(Offset.zero & size)
      ..transform(transform.value.storage)
      ..translate(origin.dx, origin.dy)
      ..scale(view.coverScale);

    final pixel = 1 / (zoom * view.coverScale);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 11 * pixel
      ..color = GrimoireColors.abyss.withValues(alpha: 0.55);
    for (final o in outlines) {
      Paint ink(double width, double alpha) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = width * pixel
        ..color = o.color.withValues(alpha: alpha);
      // Atlas style: a faint tint, a wider band of colour along the frontier, then
      // the line itself over a dark edge that keeps it readable on snow and forest.
      // Clipped to the territory, so only the inner half of each stroke shows: on a
      // shared frontier both civs' lines run side by side, neither hides the other.
      canvas
        ..save()
        ..clipPath(o.path)
        ..drawPath(o.path, Paint()..color = o.color.withValues(alpha: 0.12))
        ..drawPath(o.path, ink(34, 0.18))
        ..drawPath(o.path, ink(20, 0.22))
        ..drawPath(o.path, edge)
        ..drawPath(o.path, ink(7, 1))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(TerritoryPainter old) =>
      old.outlines != outlines || old.view.viewport != view.viewport ||
      old.view.imageSize != view.imageSize;
}
