import 'dart:math';

import 'package:flutter/painting.dart';

/// A grid cell address.
typedef CellCoord = ({int q, int r});

/// Geometry of a map grid: where each cell sits on the grid's canvas.
///
/// WHAT: centres, corners, neighbours and hit testing for the two grid types —
/// pointy-top hexes in odd-r offset coordinates, and squares.
/// WHY shared: the map editor and the home map must agree on where cell (q, r) is,
/// or an event placed in the editor would show up elsewhere on the home map.
/// HOW: everything is expressed in canvas units; [cellSize] is the hex outer
/// radius or the square's side. NOTE the first hex is CENTRED on the canvas origin,
/// so the top row and left column are half outside the canvas.
class GridGeometry {
  const GridGeometry({
    required this.gridType,
    required this.cols,
    required this.rows,
    required this.cellSize,
  });

  final String gridType; // 'hex' | 'square'
  final int cols;
  final int rows;
  final double cellSize;

  bool get isHex => gridType == 'hex';

  /// The canvas the editor lays the map image over (`BoxFit.cover`).
  Size get canvasSize => isHex
      ? Size(cellSize * sqrt(3) * (cols + 0.5), cellSize * 1.5 * rows + cellSize * 0.5)
      : Size(cellSize * cols, cellSize * rows);

  /// Centre of cell ([q], [r]). Odd hex rows are shifted right by half a hex,
  /// which keeps columns visually straight (rectangular bounding box).
  Offset centerOf(int q, int r) => isHex
      ? Offset(cellSize * sqrt(3) * (q + (r % 2) * 0.5), cellSize * 1.5 * r)
      : Offset(q * cellSize + cellSize / 2, r * cellSize + cellSize / 2);

  /// Corners in drawing order; edge i joins corner i to corner i+1.
  List<Offset> cornersOf(int q, int r) {
    final c = centerOf(q, r);
    if (isHex) {
      return List.generate(6, (i) {
        // Pointy-top: angle starts at -30°
        final angle = (pi / 180) * (60 * i - 30);
        return Offset(c.dx + cellSize * cos(angle), c.dy + cellSize * sin(angle));
      });
    }
    final x = q * cellSize;
    final y = r * cellSize;
    return [
      Offset(x, y),
      Offset(x + cellSize, y),
      Offset(x + cellSize, y + cellSize),
      Offset(x, y + cellSize),
    ];
  }

  /// Closed outline of a cell.
  Path pathOf(int q, int r) => Path()..addPolygon(cornersOf(q, r), true);

  /// Neighbours indexed by edge (see [cornersOf]); null = outside the grid.
  /// Hex order: E, SE, SW, W, NW, NE. Square order: N, E, S, W.
  List<CellCoord?> neighboursOf(int q, int r) {
    final offsets = !isHex
        ? const [(0, -1), (1, 0), (0, 1), (-1, 0)]
        : r % 2 == 0
            ? const [(1, 0), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1)]
            : const [(1, 0), (1, 1), (0, 1), (-1, 0), (0, -1), (1, -1)];
    return [
      for (final (dq, dr) in offsets)
        contains(q + dq, r + dr) ? (q: q + dq, r: r + dr) : null,
    ];
  }

  bool contains(int q, int r) => q >= 0 && q < cols && r >= 0 && r < rows;

  /// Cell under a canvas point, or null outside a square grid.
  ///
  /// Hex rows and columns are found by inverting [centerOf] and rounding, then
  /// clamped to the grid: a click in the half-hex margins picks the nearest cell.
  CellCoord? coordAt(Offset p) {
    if (!isHex) {
      final q = (p.dx / cellSize).floor();
      final r = (p.dy / cellSize).floor();
      return contains(q, r) ? (q: q, r: r) : null;
    }
    final r = (p.dy / (1.5 * cellSize)).round().clamp(0, rows - 1);
    final q = (p.dx / (sqrt(3) * cellSize) - (r % 2) * 0.5).round().clamp(0, cols - 1);
    return (q: q, r: r);
  }
}
