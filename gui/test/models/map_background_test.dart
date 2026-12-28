// Which background a map shows, and what the GM is told about it.
import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/data/repositories/map_painting_repository.dart';
import 'package:aurelm_gui/models/map_background.dart';

void main() {
  MapBackground of(String? status,
      {String? own, String? painted, bool cells = true, bool bot = true}) {
    final MapPainting painting = (hasCells: cells, imagePath: painted, status: status);
    return MapBackground.of(
        ownImage: own, paintedImage: painted, painting: painting, botRunning: bot);
  }

  test('the image chosen by the GM wins, whatever the painter does', () {
    for (final status in [null, 'painting', 'ready', 'failed']) {
      final b = of(status, own: '/a.png', painted: '/p.jpg');
      expect((b.path, b.painted, b.message), ('/a.png', false, null), reason: '$status');
    }
  });

  test('never painted: painting when the bot runs, waiting for it otherwise', () {
    expect(of(null).message, 'Peinture de la carte en cours…');
    expect(of(null, bot: false).phase, PaintingPhase.waiting);
    expect(of(null, cells: false).phase, PaintingPhase.idle);
  });

  test('the old painting stays during the next one and after a failure', () {
    for (final (status, phase) in [
      ('painting', PaintingPhase.painting),
      ('failed', PaintingPhase.failed),
      ('ready', PaintingPhase.idle),
    ]) {
      final b = of(status, painted: '/p.jpg');
      expect((b.path, b.painted, b.phase), ('/p.jpg', true, phase));
    }
  });

  test('a painting whose file is lost is being made again', () {
    expect(of('ready').phase, PaintingPhase.painting);
  });
}
