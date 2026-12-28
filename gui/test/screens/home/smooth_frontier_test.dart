// Territory frontiers: no hexagon teeth, no gap between neighbours.
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/screens/home/world_map/map_placement.dart';
import 'package:aurelm_gui/screens/home/world_map/smooth_frontier.dart';
import 'package:aurelm_gui/utils/grid_geometry.dart';

void main() {
  GridGeometry grid(String type) =>
      MapPlacement(gridType: type, cols: 40, rows: 40, imageSize: const Size(1000, 1000)).grid;

  Map<CellCoord, int> block(int civ, int q0, int q1, int r0, int r1) => {
        for (var q = q0; q <= q1; q++)
          for (var r = r0; r <= r1; r++) (q: q, r: r): civ,
      };

  double area(List<Offset> loop) {
    var sum = 0.0;
    for (var i = 0; i < loop.length; i++) {
      final a = loop[i], b = loop[(i + 1) % loop.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  test('hex: the side of a territory is a line, not a saw', () {
    final g = grid('hex');
    final loop = smoothFrontiers(owners: block(1, 5, 20, 5, 24), grid: g)[1]!.single;
    final left = g.centerOf(5, 0).dx;
    // Middle of the left side, away from the corners.
    final side = [
      for (final p in loop)
        if (p.dx < left + g.cellSize && p.dy > g.centerOf(5, 9).dy && p.dy < g.centerOf(5, 20).dy)
          p.dx,
    ];
    expect(side.length, greaterThan(10));
    expect(side.reduce(max) - side.reduce(min), lessThan(0.15 * g.cellSize),
        reason: 'the raw grid swings by more than 0.4 cell');
  });

  test('smoothing keeps the size of the territory', () {
    final g = grid('hex');
    final loop = smoothFrontiers(owners: block(1, 5, 20, 5, 24), grid: g)[1]!.single;
    final cells = 16 * 20 * 1.5 * sqrt(3) * g.cellSize * g.cellSize;
    expect(area(loop) / cells, closeTo(1, 0.03));
  });

  test('neighbours share the very same curve', () {
    for (final type in ['hex', 'square']) {
      final g = grid(type);
      final f = smoothFrontiers(
          owners: {...block(1, 5, 14, 5, 20), ...block(2, 15, 25, 8, 24)}, grid: g);
      bool inside(Offset p) =>
          p.dy > g.centerOf(0, 9).dy && p.dy < g.centerOf(0, 19).dy &&
          (p.dx - g.centerOf(15, 10).dx).abs() < 1.5 * g.cellSize;
      final a = f[1]!.single.where(inside).toList();
      final b = f[2]!.single.where(inside).toList();
      expect(a, isNotEmpty);
      expect(a.length, b.length, reason: type);
      for (final p in a) {
        final gap = b.map((o) => (o - p).distance).reduce(min);
        expect(gap, lessThan(1e-6 * g.cellSize), reason: '$type at $p');
      }
    }
  });

  test('a border does not jump where a third zone begins', () {
    final g = grid('hex');
    final loop = smoothFrontiers(
        owners: {...block(1, 5, 14, 5, 30), ...block(2, 15, 25, 5, 17)}, grid: g)[1]!.single;
    // Right side of civ 1, around the row where civ 2 stops.
    final side = [
      for (final p in loop)
        if ((p.dx - g.centerOf(15, 10).dx).abs() < 1.5 * g.cellSize &&
            p.dy > g.centerOf(0, 12).dy && p.dy < g.centerOf(0, 23).dy)
          p.dx,
    ];
    expect(side.reduce(max) - side.reduce(min), lessThan(0.6 * g.cellSize),
        reason: 'the raw corners swing by 0.87 cell');
  });

  test('a hole, an islet and a lone cell each get their own loop', () {
    final g = grid('hex');
    final owners = {...block(1, 5, 14, 5, 14), (q: 30, r: 30): 1}..remove((q: 10, r: 10));
    final loops = smoothFrontiers(owners: owners, grid: g)[1]!;
    expect(loops, hasLength(3));
    for (final l in loops) {
      expect(area(l), greaterThan(0.5 * g.cellSize * g.cellSize), reason: 'not collapsed');
    }
    final path = smoothPath(loops);
    expect(path.contains(g.centerOf(7, 7)), isTrue);
    expect(path.contains(g.centerOf(10, 10)), isFalse, reason: 'the hole is not filled');
    expect(path.contains(g.centerOf(30, 30)), isTrue);
  });

  test('square cells touching by a corner stay separate', () {
    final loops = smoothFrontiers(
        owners: {(q: 3, r: 3): 1, (q: 4, r: 4): 1}, grid: grid('square'))[1]!;
    expect(loops, hasLength(2));
  });

  test('a territory over the whole grid is closed', () {
    final loops = smoothFrontiers(owners: block(1, 0, 39, 0, 39), grid: grid('hex'))[1]!;
    expect(loops, hasLength(1));
  });
}
