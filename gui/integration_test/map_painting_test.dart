// E2E — Aurelm paints the background of a map that has cells and no image.
//
// WHAT: the real app AND the real bot, on a copy of the fixture base. The bot runs in its
// own process, like in production, and paints for good: nothing of the painter is faked.
// WHY: the background crosses two processes through the database and the disk; only the
// whole path proves that it shows up by itself and that a failure leaves the app alive.
//
// Needs a Python with bot/requirements.txt: AURELM_PYTHON, else `python3` / `python`.
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurelm_gui/app.dart';
import 'package:aurelm_gui/core/navigation/app_shell.dart';
import 'package:aurelm_gui/data/database.dart';
import 'package:aurelm_gui/providers/bot_provider.dart';
import 'package:aurelm_gui/providers/database_provider.dart';
import 'package:aurelm_gui/providers/enrollment_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/map/widgets/grid_painter.dart';
import 'package:aurelm_gui/services/sync_service.dart';
import 'package:aurelm_gui/services/update_service.dart';

final _gui = Directory.current.path;

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _pumpFor(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Pumps until [condition] holds: the painter works at its own pace.
Future<void> _until(WidgetTester tester, String what, bool Function() condition) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > const Duration(seconds: 90)) fail('never happened: $what');
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  expect(_key(key), findsOneWidget, reason: '$key must be on screen');
  await tester.tap(_key(key));
  await _pumpFor(tester);
}

/// File shown by the image widget [key], null when there is none.
String? _shown(WidgetTester tester, String key) {
  final found = _key(key).evaluate();
  if (found.isEmpty) return null;
  return ((found.single.widget as Image).image as FileImage).file.path.replaceAll(r'\', '/');
}

/// Stands in for the system's file window, which a test cannot click.
class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.path);

  final String path;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async =>
      FilePickerResult([PlatformFile(path: path, name: 'mienne.png', size: File(path).lengthSync())]);
}

/// The app on a copy of the fixture, and the means to start its bot.
class _World {
  _World(this.dir, this.port);

  final Directory dir;
  final int port;
  late final AurelmDatabase db;
  Process? _bot;

  String get dbPath => '${dir.path}/partie.db';

  static Future<_World> boot(WidgetTester tester) async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final world = _World(Directory.systemTemp.createTempSync('aurelm_paint_'), socket.port);
    await socket.close();
    addTearDown(world._close);
    File('$_gui/integration_test/fixtures/e2e.db').copySync(world.dbPath);

    await tester.binding.setSurfaceSize(const Size(1600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({'aurelm_db_path': world.dbPath});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        autoStartBotProvider.overrideWith((ref) async {}),
        syncServiceProvider.overrideWithValue(SyncService(port: world.port)),
        setupCompleteProvider.overrideWith((ref) async => true),
        updateServiceProvider
            .overrideWithValue(UpdateService(manifestUrl: 'http://127.0.0.1:9/none.json')),
      ],
      child: const AurelmApp(),
    ));
    await _pumpFor(tester, frames: 16);
    world.db = ProviderScope.containerOf(tester.element(find.byType(AppShell)))
        .read(databaseProvider)!;

    // Sea on the left, a forest above, grassland below, as an imported world stores them.
    await world.db.customStatement(
        'INSERT INTO map_maps (id, name, grid_type, grid_cols, grid_rows, created_at) '
        "VALUES (1, 'Monde peint', 'square', 12, 8, '2024-01-01')");
    await world.db.customStatement('''
      WITH RECURSIVE n(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < 95)
      INSERT INTO map_cells (map_id, q, r, terrain_type, metadata)
      SELECT 1, i % 12, i / 12, CASE WHEN i % 12 < 3 THEN 'ocean' ELSE 'plain' END,
             CASE WHEN i % 12 < 3 THEN '{"water": {"is_ocean": true}, "elevation_m": -400}'
                  WHEN i / 12 < 3 THEN '{"biome": "temperate_forest", "elevation_m": 200}'
                  ELSE '{"biome": "grassland", "elevation_m": 200}' END
      FROM n''');
    world.db.markTablesUpdated({world.db.mapMaps, world.db.mapCells});
    await _pumpFor(tester, frames: 12);
    return world;
  }

  Future<void> startBot() async {
    final python =
        Platform.environment['AURELM_PYTHON'] ?? (Platform.isWindows ? 'python' : 'python3');
    final bot = _bot = await Process.start(
        python, ['-m', 'bot', '--db', dbPath, '--port', '$port', '--stop-with-parent'],
        workingDirectory: Directory(_gui).parent.path);
    // Unread pipes fill up and block the bot. Its log is what explains a failed test.
    bot.stdout.drain<void>();
    bot.stderr.listen(stderr.add);
  }

  Future<void> _close() async {
    _bot?.kill();
    await _bot?.exitCode;
    // Best effort: Drift may still hold the file on Windows.
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const home = 'map-layer-image';
  const editor = 'map-editor-background';

  testWidgets('the map paints itself, follows its cells, and yields to the GM', (tester) async {
    final world = await _World.boot(tester);
    expect(_shown(tester, home), isNull);
    expect(_key('map-painting-waiting'), findsOneWidget, reason: 'no bot to paint yet');

    // The bot starts: the map says it is being painted, then appears without a click.
    await world.startBot();
    await _until(tester, 'painting announced',
        () => find.text('Peinture de la carte en cours…').evaluate().isNotEmpty);
    await _until(tester, 'painted map on the home', () => _shown(tester, home) != null);
    final first = _shown(tester, home)!;
    expect(first, contains('/maps/peintes/partie/carte-1-'));
    await _until(tester, 'nothing left to say',
        () => find.textContaining('Peinture').evaluate().isEmpty);

    // The GM turns a cell into sea in the editor.
    await _tap(tester, 'shell-tab-maps');
    expect(_shown(tester, editor), first);
    expect(_key('map-background-painted'), findsOneWidget);
    final canvas = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is GridPainter);
    // Cells are 30 px wide at the editor's default zoom: the middle of cell (6, 5).
    await tester.tapAt(tester.getTopLeft(canvas) + const Offset(195, 165));
    await _pumpFor(tester);
    await _tap(tester, 'cell-terrain-6-5');
    await tester.tap(find.text('sea').last);
    await _pumpFor(tester);

    final cell = await world.db
        .customSelect('SELECT metadata FROM map_cells WHERE q = 6 AND r = 5')
        .getSingle();
    expect(jsonDecode(cell.read<String>('metadata')),
        {'biome': 'grassland', 'elevation_m': 200, 'terrain_source': 'gm'},
        reason: 'his choice is marked, the imported facts survive');

    // The old background stays up while the new one is painted.
    await _until(tester, 'repainting announced',
        () => _key('map-painting-painting').evaluate().isNotEmpty);
    expect(_shown(tester, editor), first);
    await _until(tester, 'repainted map', () => _shown(tester, editor) != first);
    final second = _shown(tester, editor)!;
    img.Pixel at(String path) {
      final image = img.decodeImage(File(path).readAsBytesSync())!;
      return image.getPixel(image.width * 13 ~/ 24, image.height * 11 ~/ 16);
    }
    expect(at(first).g, greaterThan(at(first).b), reason: 'cell (6, 5) was grassland');
    expect(at(second).b, greaterThan(at(second).r + 30), reason: 'and is sea now');

    // The GM's own image replaces the painting, and is not painted over.
    final own = img.Image(width: 120, height: 80);
    img.fill(own, color: img.ColorRgb8(200, 30, 30));
    final source = File('${world.dir.path}/mienne.png')..writeAsBytesSync(img.encodePng(own));
    FilePicker.platform = _FakeFilePicker(source.path);
    await _tap(tester, 'map-pick-image');
    await _until(tester, 'own image shown',
        () => _shown(tester, editor)?.endsWith('/maps/mienne.png') ?? false);
    await tester.tapAt(tester.getTopLeft(canvas) + const Offset(195, 135));
    await _pumpFor(tester);
    await _tap(tester, 'cell-terrain-6-4');
    await tester.tap(find.text('sea').last);
    await _pumpFor(tester, frames: 48); // longer than the painter waits
    expect(_shown(tester, editor), endsWith('/maps/mienne.png'));
    expect(_shown(tester, home) ?? _shown(tester, editor), endsWith('/maps/mienne.png'));
    expect(File('${world.dir.path}/maps/mienne.png').readAsBytesSync(), source.readAsBytesSync());

    // Back to the painted background, which then catches up with the last change.
    await _tap(tester, 'map-use-painted');
    await _until(tester, 'painted background back', () => _shown(tester, editor) == second);
    await _until(tester, 'caught up', () => _shown(tester, editor) != second);
    expect(_key('map-background-painted'), findsOneWidget);
  });

  testWidgets('a painting that fails is reported, and can be tried again', (tester) async {
    final world = await _World.boot(tester);
    // A file where the painter wants its folder: writing the image fails for real.
    final obstacle = File('${world.dir.path}/maps/peintes')
      ..createSync(recursive: true);
    await world.startBot();
    await _until(tester, 'failure reported',
        () => _key('map-painting-failed').evaluate().isNotEmpty);
    expect(find.text('La carte n\'a pas pu être peinte.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    obstacle.deleteSync();
    await _tap(tester, 'map-painting-retry');
    await _until(tester, 'painted after all', () => _shown(tester, home) != null);
    expect(_key('map-painting-failed'), findsNothing);
  });
}
