import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../models/map_with_details.dart';
import '../../../utils/grid_geometry.dart';

// ---------------------------------------------------------------------------
// Terrain → color palette
// ---------------------------------------------------------------------------

const _terrainColors = {
  'plain':    Color(0xFF8BC34A),
  'forest':   Color(0xFF388E3C),
  'mountain': Color(0xFF9E9E9E),
  'coast':    Color(0xFF80DEEA),
  'sea':      Color(0xFF1565C0),
  'desert':   Color(0xFFFFD54F),
  'swamp':    Color(0xFF558B2F),
};

Color _terrainColor(String type) =>
    _terrainColors[type] ?? const Color(0xFF616161);

// ---------------------------------------------------------------------------
// Civ border colors (solid, cycled by civ index)
// ---------------------------------------------------------------------------

const _civColors = [
  Color(0xFFE53935), // red
  Color(0xFF1E88E5), // blue
  Color(0xFF43A047), // green
  Color(0xFFFB8C00), // orange
  Color(0xFF8E24AA), // purple
  Color(0xFF00ACC1), // cyan
];

// ---------------------------------------------------------------------------
// GridPainter
// ---------------------------------------------------------------------------

/// CustomPainter that draws a hex (pointy-top) or square grid over [cells].
/// Selected cell is highlighted with a white border.
class GridPainter extends CustomPainter {
  final List<MapCellWithDetails> cells;
  final String gridType; // 'hex' | 'square'
  final int gridCols;
  final int gridRows;
  final double cellSize; // hex: size = outer radius; square: side length
  final ({int q, int r})? selectedCell;

  /// Under 1, the background image shows through the terrain colours.
  final double terrainOpacity;

  /// Cell placement, shared with the home map.
  late final GridGeometry _geometry = GridGeometry(
      gridType: gridType, cols: gridCols, rows: gridRows, cellSize: cellSize);

  /// Maps civ name → tint index so each civ gets a consistent overlay color.
  final Map<String, int> _civIndex = {};

  GridPainter({
    required this.cells,
    required this.gridType,
    required this.gridCols,
    required this.gridRows,
    required this.cellSize,
    this.selectedCell,
    this.terrainOpacity = 1,
  }) {
    // Pre-assign tint indices for all civs encountered in cells
    int idx = 0;
    for (final c in cells) {
      if (c.civName != null && !_civIndex.containsKey(c.civName)) {
        _civIndex[c.civName!] = idx++ % _civColors.length;
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Build a fast lookup: (q,r) → civName
    final cellMap = <({int q, int r}), MapCellWithDetails>{};
    for (final c in cells) {
      cellMap[(q: c.cell.q, r: c.cell.r)] = c;
    }

    final terrainPaint = Paint()..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.black26;
    final selectedPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = Colors.white;

    final labelStyle = TextStyle(
      fontSize: cellSize * 0.22,
      color: Colors.white,
      shadows: const [Shadow(blurRadius: 2, color: Colors.black54)],
    );

    for (int r = 0; r < gridRows; r++) {
      for (int q = 0; q < gridCols; q++) {
        final key = (q: q, r: r);
        final detail = cellMap[key];
        final terrain = detail?.cell.terrainType ?? 'plain';
        final civName = detail?.civName;
        final label = detail?.cell.label;
        final isSelected = selectedCell?.q == q && selectedCell?.r == r;

        final path = _geometry.pathOf(q, r);

        // Fill terrain color
        terrainPaint.color = _terrainColor(terrain).withValues(alpha: terrainOpacity);
        canvas.drawPath(path, terrainPaint);

        // Grid border
        canvas.drawPath(path, borderPaint);

        // Civ territory: radial gradient clipped to cell shape.
        // Transparent at center → civ color at edges, never exceeds the cell.
        if (civName != null) {
          final civIdx = _civIndex[civName] ?? 0;
          _drawCivGradient(canvas, q, r,
              _civColors[civIdx % _civColors.length], cellMap, civName);
        }

        // Selection highlight
        if (isSelected) {
          canvas.drawPath(path, selectedPaint);
        }

        // Label text
        if (label != null && label.isNotEmpty) {
          _drawLabel(canvas, label, _geometry.centerOf(q, r), labelStyle);
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Civ gradient fill
  // ---------------------------------------------------------------------------

  /// Per-edge inward linear gradient.
  /// Each exterior edge (facing a different/absent civ) gets a gradient from
  /// civ color at the edge → transparent toward center.
  /// Shared edges between same-civ cells are skipped: no border between allies.
  void _drawCivGradient(
    Canvas canvas,
    int q,
    int r,
    Color civColor,
    Map<({int q, int r}), MapCellWithDetails> cellMap,
    String civName,
  ) {
    final center = _geometry.centerOf(q, r);
    final path = _geometry.pathOf(q, r);

    // Depth inward that the gradient fades over
    final depth = cellSize * 0.40;

    void drawEdge(Offset a, Offset b, ({int q, int r})? nbCoord) {
      final nbCiv = nbCoord != null ? cellMap[nbCoord]?.civName : null;
      if (nbCiv == civName) return; // interior edge → skip

      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      final dx = center.dx - mid.dx;
      final dy = center.dy - mid.dy;
      final dist = sqrt(dx * dx + dy * dy);
      if (dist == 0) return;
      final inner = Offset(
          mid.dx + dx / dist * depth, mid.dy + dy / dist * depth);

      final shader = ui.Gradient.linear(
        mid, inner,
        [civColor.withAlpha(200), civColor.withAlpha(0)],
      );
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.fill
        ..shader = shader);
    }

    final corners = _geometry.cornersOf(q, r);
    final neighbors = _geometry.neighboursOf(q, r);
    for (int i = 0; i < corners.length; i++) {
      drawEdge(corners[i], corners[(i + 1) % corners.length], neighbors[i]);
    }
  }

  // ---------------------------------------------------------------------------
  // Label drawing
  // ---------------------------------------------------------------------------

  void _drawLabel(Canvas canvas, String text, Offset center, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: cellSize * 1.5);
    tp.paint(
      canvas,
      center - Offset(tp.width / 2, tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(GridPainter old) =>
      old.cells != cells ||
      old.selectedCell != selectedCell ||
      old.terrainOpacity != terrainOpacity ||
      old.cellSize != cellSize;

  // ---------------------------------------------------------------------------
  // Hit testing — inverse geometry for tap detection
  // ---------------------------------------------------------------------------

  /// Convert a local tap position to (q, r) grid coordinates.
  /// Returns null if outside the grid.
  static ({int q, int r})? coordAt(
    Offset localPos,
    String gridType,
    int gridCols,
    int gridRows,
    double cellSize,
  ) {
    return GridGeometry(
            gridType: gridType, cols: gridCols, rows: gridRows, cellSize: cellSize)
        .coordAt(localPos);
  }
}
