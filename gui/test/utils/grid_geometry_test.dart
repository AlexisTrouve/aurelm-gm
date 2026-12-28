// The grid geometry shared by the map editor and the home map. The expected
// values are the editor's historical formulas, so the extraction cannot drift.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/utils/grid_geometry.dart';

GridGeometry _grid(String type) =>
    GridGeometry(gridType: type, cols: 7, rows: 5, cellSize: 30);

void main() {
  test('hex centres: first cell on the origin, odd rows shifted by half a hex', () {
    final g = _grid('hex');
    expect(g.centerOf(0, 0), Offset.zero);
    expect(g.centerOf(2, 1).dx, closeTo(30 * sqrt(3) * 2.5, 1e-9));
    expect(g.centerOf(2, 1).dy, 45);
  });

  test('square centres sit in the middle of the cell', () {
    expect(_grid('square').centerOf(2, 1), const Offset(75, 45));
  });

  for (final type in ['hex', 'square']) {
    test('$type: every centre maps back to its own cell', () {
      final g = _grid(type);
      for (var r = 0; r < g.rows; r++) {
        for (var q = 0; q < g.cols; q++) {
          expect(g.coordAt(g.centerOf(q, r)), (q: q, r: r));
        }
      }
    });

    test('$type: neighbour i shares edge i, and no neighbour leaves the grid', () {
      final g = _grid(type);
      for (var r = 0; r < g.rows; r++) {
        for (var q = 0; q < g.cols; q++) {
          final corners = g.cornersOf(q, r);
          final neighbours = g.neighboursOf(q, r);
          expect(neighbours.length, corners.length);
          for (var i = 0; i < corners.length; i++) {
            final n = neighbours[i];
            if (n == null) continue;
            expect(g.contains(n.q, n.r), isTrue);
            final middle = (corners[i] + corners[(i + 1) % corners.length]) / 2;
            final between = (g.centerOf(q, r) + g.centerOf(n.q, n.r)) / 2;
            expect((middle - between).distance, lessThan(1e-6), reason: '($q,$r) edge $i');
          }
        }
      }
    });
  }

  test('a point outside a square grid is no cell', () {
    expect(_grid('square').coordAt(const Offset(-1, 5)), isNull);
    expect(_grid('square').coordAt(const Offset(5, 151)), isNull);
  });
}
