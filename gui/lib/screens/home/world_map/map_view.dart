import 'dart:math';

import 'package:flutter/widgets.dart';

/// How the map image fills the viewport, before the GM zooms or pans.
///
/// WHAT: the image covers the viewport, centred; the part that overflows is
/// reachable by panning ([overflow]).
/// WHY: three coordinate spaces meet here — image pixels (where cells are placed),
/// the SCENE (the viewer's own space, origin at the viewport's top-left when
/// nothing is zoomed) and the screen (scene through the viewer's transform).
class MapView {
  const MapView({required this.viewport, required this.imageSize});

  final Size viewport;
  final Size imageSize;

  /// Screen pixels per image pixel at zoom 1.
  double get coverScale =>
      max(viewport.width / imageSize.width, viewport.height / imageSize.height);

  Size get worldSize => imageSize * coverScale;

  EdgeInsets get overflow => EdgeInsets.symmetric(
        horizontal: max(0, (worldSize.width - viewport.width) / 2),
        vertical: max(0, (worldSize.height - viewport.height) / 2),
      );

  Offset toScene(Offset image) =>
      viewport.center(Offset.zero) + (image - imageSize.center(Offset.zero)) * coverScale;

  /// [transform] as it was in [previous], adapted to this viewport: same zoom, same
  /// place at the centre. Without it, enlarging the window while zoomed on an edge
  /// would uncover the void beyond the map.
  Matrix4 carryOver(Matrix4 transform, MapView previous) {
    final zoom = transform.getMaxScaleOnAxis();
    final t = transform.getTranslation();
    final oldCentre = previous.viewport.center(Offset.zero);
    final seen = (oldCentre - Offset(t.x, t.y)) / zoom - oldCentre;
    final centre = viewport.center(Offset.zero);
    final moved = centre - (centre + seen * (coverScale / previous.coverScale)) * zoom;

    double clampAxis(double value, double view, double margin) =>
        value.clamp(view - zoom * (view + margin), zoom * margin);
    return Matrix4.identity()
      ..translateByDouble(
        clampAxis(moved.dx, viewport.width, overflow.left),
        clampAxis(moved.dy, viewport.height, overflow.top),
        0,
        1,
      )
      ..scaleByDouble(zoom, zoom, 1, 1);
  }
}
