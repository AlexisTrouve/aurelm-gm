import 'package:flutter/painting.dart';

import '../../../models/map_overlay.dart';

/// Markers drawn at one spot. [at] is the first item's position.
class MarkerGroup<T> {
  MarkerGroup(this.at, T first) : items = [first];

  final Offset at;
  final List<T> items;
}

/// A place and whether its name fits without covering another one.
typedef PlacedPlace = ({MapPlace place, Offset at, bool named});

/// Where every marker goes at a given zoom.
///
/// WHAT: positions in zoomed scene pixels; adding the viewer's translation gives
/// the screen position.
/// WHY: markers keep their size while the map shrinks, so on a wide grid they would
/// pile up into an unreadable heap when zoomed out. Events of one cell always share
/// a marker; neighbouring cells join it only while they are too close to be told
/// apart, and split again on zooming in.
/// HOW: depends on the zoom alone, not on panning, so it is computed once per zoom.
class OverlayLayout {
  OverlayLayout({
    required this.zoom,
    required Offset Function(int q, int r) sceneOf,
    required List<MapEvent> events,
    required List<MapPlace> places,
    required List<MapToken> tokens,
  })  : events = _group(events, (e) => sceneOf(e.q, e.r) * zoom, eventSpacing),
        tokens = _group(tokens, (t) => sceneOf(t.q, t.r) * zoom, tokenSpacing),
        places = _placeNames(places, (p) => sceneOf(p.q, p.r) * zoom);

  /// Closest two markers of a kind may be, in screen pixels.
  static const double eventSpacing = 54;
  static const double tokenSpacing = 34;

  final double zoom;
  final List<MarkerGroup<MapEvent>> events;
  final List<MarkerGroup<MapToken>> tokens;
  final List<PlacedPlace> places;

  /// Greedy grouping in the given order (the first item is the group's face), over
  /// buckets one spacing wide so each item only checks the groups around it.
  static List<MarkerGroup<T>> _group<T>(
      List<T> items, Offset Function(T) position, double spacing) {
    final groups = <MarkerGroup<T>>[];
    final buckets = <(int, int), List<MarkerGroup<T>>>{};

    MarkerGroup<T>? near(Offset at, int bx, int by) {
      for (var x = bx - 1; x <= bx + 1; x++) {
        for (var y = by - 1; y <= by + 1; y++) {
          final bucket = buckets[(x, y)];
          if (bucket == null) continue;
          for (final g in bucket) {
            if ((g.at - at).distance < spacing) return g;
          }
        }
      }
      return null;
    }

    for (final item in items) {
      final at = position(item);
      final bx = (at.dx / spacing).floor();
      final by = (at.dy / spacing).floor();
      final group = near(at, bx, by);
      if (group != null) {
        group.items.add(item);
      } else {
        final g = MarkerGroup<T>(at, item);
        groups.add(g);
        (buckets[(bx, by)] ??= []).add(g);
      }
    }
    return groups;
  }

  /// Name the places in order, skipping a name that would cover an earlier one.
  static List<PlacedPlace> _placeNames(
      List<MapPlace> places, Offset Function(MapPlace) position) {
    final taken = <Rect>[];
    return [
      for (final p in places)
        () {
          final at = position(p);
          // Estimated from the label's font size: measuring every text on every
          // zoom step would cost more than an approximate margin.
          final label = Rect.fromCenter(
              center: at + const Offset(0, 30), width: p.name.length * 8.5 + 26, height: 26);
          final named = !taken.any(label.overlaps);
          if (named) taken.add(label);
          return (place: p, at: at, named: named);
        }(),
    ];
  }
}
