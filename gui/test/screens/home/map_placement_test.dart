// Cell -> image -> screen, for the home map.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/screens/home/world_map/map_placement.dart';
import 'package:aurelm_gui/screens/home/world_map/map_view.dart';

void main() {
  MapPlacement placement(String type, Size image, {int cols = 10, int rows = 10}) =>
      MapPlacement(gridType: type, cols: cols, rows: rows, imageSize: image);

  void expectOffset(Offset actual, Offset expected) =>
      expect((actual - expected).distance, lessThan(1e-6), reason: '$actual vs $expected');

  test('square grid, image of the same proportions: plain division', () {
    final p = placement('square', const Size(200, 200));
    expectOffset(p.cellCenter(0, 0), const Offset(10, 10));
    expectOffset(p.cellCenter(9, 4), const Offset(190, 90));
  });

  test('image wider than the grid: the grid covers its middle, cells stay square', () {
    final p = placement('square', const Size(400, 100));
    expectOffset(p.cellCenter(0, 0), const Offset(155, 5));
    expectOffset(p.cellCenter(9, 9), const Offset(245, 95));
    expect(p.cellAt(const Offset(100, 50)), isNull, reason: 'outside the grid');
  });

  test('image taller than the grid', () {
    final p = placement('square', const Size(100, 400));
    expectOffset(p.cellCenter(0, 0), const Offset(5, 155));
    expect(p.cellAt(const Offset(50, 100)), isNull);
  });

  test('hex grid: the first cell is centred on the grid corner', () {
    // Canvas of a 10 x 10 hex grid: 18.187 x 15.5. It is wider than the square
    // image, so the grid spans the image's width and leaves a band above and below.
    final p = placement('hex', const Size(1000, 1000));
    expect(p.cellCenter(0, 0).dx, closeTo(0, 1e-6));
    expect(p.cellCenter(0, 0).dy, closeTo(500 - 15.5 / 18.18653 * 500, 0.01));
  });

  for (final type in ['hex', 'square']) {
    for (final image in const [Size(1600, 1000), Size(300, 900), Size(512, 512)]) {
      test('$type on $image: every cell comes back from its image position', () {
        final p = placement(type, image, cols: 13, rows: 9);
        for (var r = 0; r < 9; r++) {
          for (var q = 0; q < 13; q++) {
            expect(p.cellAt(p.cellCenter(q, r)), (q: q, r: r));
          }
        }
      });
    }
  }

  group('MapView', () {
    const view = MapView(viewport: Size(800, 400), imageSize: Size(200, 200));

    test('the image covers the viewport, centred, and the excess can be panned to', () {
      expect(view.coverScale, 4);
      expect(view.overflow, const EdgeInsets.symmetric(vertical: 200));
      expectOffset(view.toScene(const Offset(100, 100)), const Offset(400, 200));
      expectOffset(view.toScene(Offset.zero), const Offset(0, -200));
    });

    Offset onScreen(MapView v, Matrix4 m, Offset image) =>
        MatrixUtils.transformPoint(m, v.toScene(image));

    test('resizing keeps the zoom and the place at the centre', () {
      final zoomed = Matrix4.identity()
        ..translateByDouble(-1000, -500, 0, 1)
        ..scaleByDouble(3, 3, 1, 1);
      const larger = MapView(viewport: Size(1000, 600), imageSize: Size(200, 200));
      final carried = larger.carryOver(zoomed, view);

      expect(carried.getMaxScaleOnAxis(), closeTo(3, 1e-9));
      // Image point that was in the middle of the 800 x 400 viewport.
      final seen = const Offset(100, 100) +
          (const Offset(1400, 700) / 3 - const Offset(400, 200)) / view.coverScale;
      expectOffset(onScreen(view, zoomed, seen), const Offset(400, 200));
      expectOffset(onScreen(larger, carried, seen), const Offset(500, 300));
    });

    test('resizing never uncovers the void beyond the map', () {
      // Zoomed on the bottom-right corner, then a much taller window.
      final corner = Matrix4.identity()
        ..translateByDouble(800 - 2 * 800, 400 - 2 * 600, 0, 1)
        ..scaleByDouble(2, 2, 1, 1);
      const taller = MapView(viewport: Size(500, 1200), imageSize: Size(200, 200));
      final carried = taller.carryOver(corner, view);
      final end = onScreen(taller, carried, const Offset(200, 200));
      expect(end.dx, greaterThanOrEqualTo(500 - 1e-6));
      expect(end.dy, greaterThanOrEqualTo(1200 - 1e-6));
    });
  });
}
