// Markers keep their size while the map shrinks: grouping and naming at each zoom,
// and the frontier of territories.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/models/map_overlay.dart';
import 'package:aurelm_gui/screens/home/world_map/map_placement.dart';
import 'package:aurelm_gui/screens/home/world_map/overlay_layout.dart';
import 'package:aurelm_gui/screens/home/world_map/territory_painter.dart';

MapEvent _event(int id, int q, int r) =>
    MapEvent(id: id, q: q, r: r, type: 'note', description: 'e$id');

OverlayLayout _layout(double zoom,
        {List<MapEvent> events = const [], List<MapPlace> places = const []}) =>
    OverlayLayout(
      zoom: zoom,
      // Cells 20 scene pixels apart.
      sceneOf: (q, r) => Offset(q * 20, r * 20),
      events: events,
      places: places,
      tokens: const [],
    );

void main() {
  test('events of one cell share a marker at every zoom', () {
    final events = [_event(1, 3, 3), _event(2, 3, 3)];
    for (final zoom in [1.0, 6.0]) {
      final groups = _layout(zoom, events: events).events;
      expect(groups, hasLength(1));
      expect(groups.single.items.map((e) => e.id), [1, 2]);
    }
  });

  test('neighbouring cells merge when zoomed out and split when zoomed in', () {
    final events = [_event(1, 3, 3), _event(2, 4, 3), _event(3, 9, 9)];
    expect(_layout(1, events: events).events, hasLength(2));
    expect(_layout(3, events: events).events, hasLength(3));
  });

  test('two markers are never closer than the spacing, on a crowded grid', () {
    final events = [
      for (var q = 0; q < 60; q++)
        for (var r = 0; r < 40; r++) _event(q * 100 + r, q, r),
    ];
    final groups = _layout(1, events: events).events;
    expect(groups.expand((g) => g.items), hasLength(events.length), reason: 'none lost');
    for (final a in groups) {
      for (final b in groups) {
        if (identical(a, b)) continue;
        expect((a.at - b.at).distance, greaterThanOrEqualTo(OverlayLayout.eventSpacing));
      }
    }
  });

  test('a name that would cover another one waits for a closer zoom', () {
    const places = [
      MapPlace(q: 1, r: 1, name: 'Premier lieu'),
      MapPlace(q: 2, r: 1, name: 'Second lieu'),
    ];
    expect(_layout(1, places: places).places.map((p) => p.named), [true, false]);
    expect(_layout(8, places: places).places.map((p) => p.named), [true, true]);
  });

  group('territoryOutlines', () {
    final placement = MapPlacement(
        gridType: 'square', cols: 4, rows: 4, imageSize: const Size(400, 400));
    int loops(Path p) => p.computeMetrics().length;

    test('only the frontier is drawn, never the edges inside a territory', () {
      final outlines = territoryOutlines(const [
        TerritoryCell(q: 1, r: 1, civId: 7),
        TerritoryCell(q: 2, r: 1, civId: 7),
      ], placement);
      expect(loops(outlines.single.path), 1, reason: 'one outline around both cells');
      // Halfway between the two cells: inside, not on a line.
      expect(outlines.single.path.contains(const Offset(200, 150)), isTrue);
    });

    test('two neighbouring civs each get their own frontier, in their own ink', () {
      final outlines = territoryOutlines(const [
        TerritoryCell(q: 1, r: 1, civId: 7),
        TerritoryCell(q: 2, r: 1, civId: 8),
      ], placement);
      expect(outlines.map((o) => loops(o.path)), [1, 1]);
      expect(outlines[0].path.contains(const Offset(150, 150)), isTrue);
      expect(outlines[0].path.contains(const Offset(250, 150)), isFalse);
      expect(outlines[0].color, isNot(outlines[1].color));
    });
  });
}
