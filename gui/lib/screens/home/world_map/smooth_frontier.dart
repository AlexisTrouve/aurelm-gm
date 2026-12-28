import 'dart:ui';

import '../../../utils/grid_geometry.dart';

/// A point of the frontier network: a grid corner or the middle of a cell edge.
///
/// Rounded coordinates, so that the cells sharing a point agree on its identity.
typedef _Node = (int, int);

/// One edge of a cell on the frontier, walked with the territory on the same side.
typedef _Edge = ({CellCoord cell, _Node from, _Node middle, _Node to});

/// Smoothing strength: enough to erase the hexagon teeth, not the shape of a bay.
const _passes = 8;

/// Rounding step of [_Node]: 1/64 of a cell, far below any distance on the grid.
const _precision = 64;

/// Closed frontier loops of each owner, in canvas units, without the grid's zigzag.
///
/// WHAT: walks the edges where control changes, chains them into loops, smooths them.
/// WHY not smooth each territory on its own: two neighbours would get two different
/// curves for their common border, with gaps and overlaps between them.
/// HOW: all frontiers form one network, smoothed once as a whole; each loop then
/// reads its points from it. Only edge middles are kept — joining them already flattens
/// most of the teeth — plus the junctions where three owners meet (no man's land
/// counts as one), which hold the network together.
Map<int, List<List<Offset>>> smoothFrontiers({
  required Map<CellCoord, int> owners,
  required GridGeometry grid,
}) {
  final edges = <int, List<_Edge>>{};
  final ownersAt = <_Node, Set<int?>>{};

  _Node nodeOf(Offset p) => (
        (p.dx / grid.cellSize * _precision).round(),
        (p.dy / grid.cellSize * _precision).round(),
      );

  for (final MapEntry(key: cell, value: owner) in owners.entries) {
    final sides = [
      for (final n in grid.neighboursOf(cell.q, cell.r)) n == null ? null : owners[n],
    ];
    if (sides.every((o) => o == owner)) continue;
    final corners = grid.cornersOf(cell.q, cell.r);
    for (var i = 0; i < corners.length; i++) {
      final from = nodeOf(corners[i]);
      // Corner i touches this cell and its neighbours across sides i-1 and i.
      (ownersAt[from] ??= {})
        ..add(owner)
        ..add(sides[i])
        ..add(sides[(i + corners.length - 1) % corners.length]);
      if (sides[i] == owner) continue;
      final next = corners[(i + 1) % corners.length];
      (edges[owner] ??= []).add((
        cell: cell,
        from: from,
        middle: nodeOf((corners[i] + next) / 2),
        to: nodeOf(next),
      ));
    }
  }

  final loops = {
    for (final MapEntry(key: owner, value: list) in edges.entries)
      owner: [
        for (final loop in _chain(list))
          [
            for (final e in loop) ...[
              if (ownersAt[e.from]!.length > 2) e.from,
              e.middle,
            ],
          ],
      ],
  };
  final points = _smoothNetwork([for (final l in loops.values) ...l]);
  final unit = grid.cellSize / _precision;
  return {
    for (final MapEntry(key: owner, value: list) in loops.entries)
      owner: [
        for (final loop in list) [for (final node in loop) points[node]! * unit],
      ],
  };
}

/// Chains edges end to start into closed loops.
///
/// On a square grid two cells may touch by a corner only, where two edges start:
/// staying on the current cell keeps their outlines apart instead of crossing them.
List<List<_Edge>> _chain(List<_Edge> edges) {
  final starting = <_Node, List<_Edge>>{};
  for (final e in edges) {
    (starting[e.from] ??= []).add(e);
  }
  final loops = <List<_Edge>>[];
  for (final first in edges) {
    if (!starting[first.from]!.contains(first)) continue;
    final loop = <_Edge>[];
    var edge = first;
    while (true) {
      loop.add(edge);
      starting[edge.from]!.remove(edge);
      final next = starting[edge.to]!;
      if (next.isEmpty) break; // Back on the first edge, already consumed.
      edge = next.firstWhere((e) => e.cell == edge.cell, orElse: () => next.first);
    }
    loops.add(loop);
  }
  return loops;
}

/// Taubin smoothing: each averaging step is followed by a slightly stronger step
/// back, which removes the teeth without shrinking the territories.
Map<_Node, Offset> _smoothNetwork(List<List<_Node>> loops) {
  // A node of a shared border is met once per neighbour: the sets count it once.
  final links = <_Node, Set<_Node>>{};
  for (final loop in loops) {
    for (var i = 0; i < loop.length; i++) {
      final a = loop[i];
      final b = loop[(i + 1) % loop.length];
      (links[a] ??= {}).add(b);
      (links[b] ??= {}).add(a);
    }
  }
  var points = {
    for (final node in links.keys) node: Offset(node.$1.toDouble(), node.$2.toDouble()),
  };
  for (var pass = 0; pass < _passes; pass++) {
    for (final weight in const [0.5, -0.53]) {
      points = {
        for (final MapEntry(key: node, value: around) in links.entries)
          node: () {
            final here = points[node]!;
            final sum = around.fold(Offset.zero, (s, n) => s + points[n]!);
            return here + (sum / around.length.toDouble() - here) * weight;
          }(),
      };
    }
  }
  return points;
}

/// Closed curves through the middles of each loop's segments, the points acting as
/// handles: no visible corner at any zoom.
Path smoothPath(Iterable<List<Offset>> loops) {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final loop in loops) {
    final start = (loop.last + loop.first) / 2;
    path.moveTo(start.dx, start.dy);
    for (var i = 0; i < loop.length; i++) {
      final end = (loop[i] + loop[(i + 1) % loop.length]) / 2;
      path.quadraticBezierTo(loop[i].dx, loop[i].dy, end.dx, end.dy);
    }
    path.close();
  }
  return path;
}
