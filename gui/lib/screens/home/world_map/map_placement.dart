import 'dart:math';

import 'package:flutter/painting.dart';

import '../../../utils/grid_geometry.dart';

/// Places grid cells on the map IMAGE.
///
/// WHAT: cell -> image pixel, and back.
/// WHY: the home map shows the whole image and no grid, whereas a cell is only
/// defined on the editor's grid canvas.
/// HOW: the editor's rule, inverted — it lays the image over the grid canvas with
/// `BoxFit.cover`, centred. When the image and the grid have different proportions,
/// the grid therefore covers only the middle of the image.
class MapPlacement {
  MapPlacement({
    required String gridType,
    required int cols,
    required int rows,
    required this.imageSize,
  }) : grid = GridGeometry(gridType: gridType, cols: cols, rows: rows, cellSize: 1);

  /// The grid in canvas units of one cell size.
  final GridGeometry grid;
  final Size imageSize;

  late final Size _canvas = grid.canvasSize;

  /// Canvas units per image pixel.
  late final double _scale =
      max(_canvas.width / imageSize.width, _canvas.height / imageSize.height);

  Offset toImage(Offset canvas) =>
      imageSize.center(Offset.zero) + (canvas - _canvas.center(Offset.zero)) / _scale;

  Offset cellCenter(int q, int r) => toImage(grid.centerOf(q, r));

  /// Cell under an image pixel; null on the part of the image the grid leaves out.
  CellCoord? cellAt(Offset image) {
    final p = (image - imageSize.center(Offset.zero)) * _scale + _canvas.center(Offset.zero);
    // Tolerance: cell centres of the first hex row and column lie exactly on the edge.
    if (!(Offset.zero & _canvas).inflate(1e-6).contains(p)) return null;
    return grid.coordAt(p);
  }
}
