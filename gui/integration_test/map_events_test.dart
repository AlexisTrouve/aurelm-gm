// E2E — the home map and the turn ribbon: events, places and pawns over the image.
//
// WHAT: boots the real app on a COPY of the fixture base, seeds a map through the
// app's own connection, then clicks the markers like the GM would.
// WHY through stable keys (`map-event-q-r`, `map-place-q-r`, `map-token-<entity>`,
// `map-event-card`): marker positions follow the image and the zoom.
//
// COMMENT: fixed-frame pumping, never pumpAndSettle (the bot-health poll is a
// periodic timer — the tree never settles).
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurelm_gui/app.dart';
import 'package:aurelm_gui/core/navigation/app_shell.dart';
import 'package:aurelm_gui/data/database.dart';
import 'package:aurelm_gui/data/repositories/map_overlay_repository.dart';
import 'package:aurelm_gui/providers/bot_provider.dart';
import 'package:aurelm_gui/providers/database_provider.dart';
import 'package:aurelm_gui/providers/enrollment_provider.dart';
import 'package:aurelm_gui/providers/map_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/entities/entity_detail_screen.dart';
import 'package:aurelm_gui/screens/home/world_map/map_medallion.dart';
import 'package:aurelm_gui/screens/home/world_map/markers.dart';
import 'package:aurelm_gui/screens/map/widgets/cell_editor_panel.dart';
import 'package:aurelm_gui/screens/timeline/turn_detail_screen.dart';
import 'package:aurelm_gui/services/update_service.dart';

final _fixtureDb = '${Directory.current.path}/integration_test/fixtures/e2e.db';

Future<void> _pumpFor(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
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
      FilePickerResult([PlatformFile(path: path, name: 'embleme.png', size: File(path).lengthSync())]);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, String key) async {
  expect(_key(key), findsOneWidget, reason: '$key must be on screen');
  await tester.tap(_key(key));
  await _pumpFor(tester);
}

/// Boots the app on a copy of the fixture, then runs [seed] on its connection.
Future<AurelmDatabase> _bootWithMap(WidgetTester tester, List<String> seed) async {
  final dir = Directory.systemTemp.createTempSync('aurelm_map_events_');
  addTearDown(() {
    // Best effort: Drift may still hold the file on Windows.
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });
  final path = '${dir.path}/e2e_map.db';
  File(_fixtureDb).copySync(path);
  // Much wider than the grid: a marker placed by plain stretching would be off.
  final image = img.Image(width: 900, height: 300);
  img.fill(image, color: img.ColorRgb8(70, 110, 60));
  File('${dir.path}/monde.png').writeAsBytesSync(img.encodePng(image));

  await tester.binding.setSurfaceSize(const Size(1600, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({'aurelm_db_path': path});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      autoStartBotProvider.overrideWith((ref) async {}),
      setupCompleteProvider.overrideWith((ref) async => true),
      updateServiceProvider
          .overrideWithValue(UpdateService(manifestUrl: 'http://127.0.0.1:9/none.json')),
    ],
    child: const AurelmApp(),
  ));
  await _pumpFor(tester, frames: 16);

  final db = ProviderScope.containerOf(tester.element(find.byType(AppShell)))
      .read(databaseProvider)!;
  for (final sql in seed) {
    await db.customStatement(sql);
  }
  db.markTablesUpdated({
    db.mapMaps,
    db.mapCells,
    db.mapCellEvents,
    db.mapCellEntities,
    db.mapEntityPawns,
  });
  await _pumpFor(tester, frames: 12);
  return db;
}

/// Fixture turns: id 1 = civ 1 T1, id 2 = civ 1 T2, id 3 = civ 2 T1.
const _smallWorld = [
  'INSERT INTO map_maps (id, name, image_path, grid_type, grid_cols, grid_rows, created_at) '
      "VALUES (1, 'Monde d''essai', 'monde.png', 'hex', 12, 8, '2024-01-01')",
  'INSERT INTO map_cells (map_id, q, r, label, entity_id, controlling_civ_id) VALUES '
      "(1, 2, 2, NULL, 3, 1), (1, 3, 2, NULL, NULL, 1), (1, 7, 1, 'Borne sans fiche', NULL, NULL)",
  'INSERT INTO map_entity_pawns (map_id, q, r, entity_id) VALUES (1, 6, 4, 1)',
  'INSERT INTO map_cell_events (id, map_id, q, r, turn_id, description, event_type) VALUES '
      "(1, 1, 3, 4, 2, 'Une escarmouche au gué.', 'battle'), "
      "(2, 1, 3, 4, 1, 'Un gué est reconnu.', 'discovery'), "
      "(3, 1, 4, 6, 2, 'La crue emporte les greniers.', 'disaster'), "
      "(4, 1, 5, 2, 3, 'Des voiles à l''horizon.', 'migration'), "
      "(5, 1, 6, 6, NULL, 'Un ermite vivrait ici.', 'note')",
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final panel = _key('shell-detail-panel');
  Finder inPanel(Finder f) => find.descendant(of: panel, matching: f);

  testWidgets('a place and a pawn open their entity sheet in the panel', (tester) async {
    await _bootWithMap(tester, _smallWorld);

    await _tap(tester, 'map-place-2-2');
    expect(inPanel(find.byType(EntityDetailScreen)), findsOneWidget);
    expect(tester.widget<EntityDetailScreen>(find.byType(EntityDetailScreen)).entityId, 3);

    // The map stays alive behind the sheet; the next click replaces the sheet.
    await _tap(tester, 'map-token-1');
    expect(tester.widget<EntityDetailScreen>(find.byType(EntityDetailScreen)).entityId, 1);
    await tester.tap(inPanel(find.byIcon(Icons.arrow_back)));
    await _pumpFor(tester);
    expect(panel, findsNothing, reason: 'one "back" returns to the map');
    expect(_key('map-place-2-2'), findsOneWidget);

    // A bare label has nothing to open.
    await _tap(tester, 'map-place-7-1');
    expect(panel, findsNothing);
  });

  testWidgets('an event opens a card with its text, then its turn', (tester) async {
    await _bootWithMap(tester, _smallWorld);

    // Two events on one cell: a single marker, a card with both.
    await _tap(tester, 'map-event-3-4');
    expect(_key('map-event-card'), findsOneWidget);
    expect(find.text('Une escarmouche au gué.'), findsOneWidget);
    expect(find.text('Un gué est reconnu.'), findsOneWidget);

    await _tap(tester, 'map-event-open-turn-1');
    expect(inPanel(find.byType(TurnDetailScreen)), findsOneWidget);
    expect(tester.widget<TurnDetailScreen>(find.byType(TurnDetailScreen)).turnId, 2);

    await _tap(tester, 'map-event-card-close');
    expect(_key('map-event-card'), findsNothing);

    // An undated event has a text but no turn to open.
    await _tap(tester, 'map-event-6-6');
    expect(_key('map-event-item-5'), findsOneWidget);
    expect(_key('map-event-open-turn-5'), findsNothing);
  });

  testWidgets('the ribbon shows the events up to the picked turn', (tester) async {
    await _bootWithMap(tester, _smallWorld);
    bool lit(String key) => tester
        .widget<EventMarker>(find.descendant(of: _key(key), matching: find.byType(EventMarker)))
        .highlighted;

    // Present: everything, and no reservation to make.
    for (final cell in ['3-4', '4-6', '5-2', '6-6']) {
      expect(_key('map-event-$cell'), findsOneWidget, reason: 'event $cell in the present');
    }
    expect(_key('map-timeless-notice'), findsNothing);

    // T1: the second civ's T1 shows although its turn id (3) is the highest.
    await _tap(tester, 'turn-ribbon-T1');
    expect(_key('map-event-5-2'), findsOneWidget);
    expect(lit('map-event-5-2'), isTrue);
    expect(_key('map-event-4-6'), findsNothing, reason: 'happens on T2');
    expect(_key('map-event-6-6'), findsNothing, reason: 'undated');
    expect(_key('map-timeless-notice'), findsOneWidget);
    // Places and pawns have no history: still there, as the notice says.
    expect(_key('map-place-2-2'), findsOneWidget);
    expect(_key('map-token-1'), findsOneWidget);

    await _tap(tester, 'turn-ribbon-T2');
    expect(_key('map-event-4-6'), findsOneWidget);
    expect(lit('map-event-4-6'), isTrue);
    expect(lit('map-event-5-2'), isFalse, reason: 'known, but older');
    expect(_key('map-event-6-6'), findsNothing);

    // An opened card follows the ribbon too.
    await _tap(tester, 'map-event-4-6');
    expect(_key('map-event-card'), findsOneWidget);
    await _tap(tester, 'turn-ribbon-T1');
    expect(_key('map-event-card'), findsNothing);

    await _tap(tester, 'turn-ribbon-present');
    expect(_key('map-event-6-6'), findsOneWidget);
  });

  testWidgets('an event added in the editor is dated and follows the ribbon', (tester) async {
    final db = await _bootWithMap(tester, _smallWorld);
    await _tap(tester, 'shell-tab-maps');
    final container = ProviderScope.containerOf(tester.element(find.byType(AppShell)));
    container.read(selectedMapIdProvider.notifier).state = 1;
    // A cell held by civ 1, whose latest turn is T2 (id 2).
    container.read(selectedCellProvider.notifier).state = (q: 2, r: 2);
    await _pumpFor(tester);

    await tester.scrollUntilVisible(_key('cell-add-event'), 120,
        scrollable: find
            .descendant(of: find.byType(CellEditorPanel), matching: find.byType(Scrollable))
            .first);
    await _tap(tester, 'cell-add-event');
    await tester.enterText(_key('add-event-description'), 'Une halle est bâtie.');
    await _tap(tester, 'add-event-save');

    final row = await db
        .customSelect("SELECT id, turn_id FROM map_cell_events WHERE description LIKE 'Une halle%'")
        .getSingle();
    expect(row.read<int>('turn_id'), 2, reason: 'latest turn of the civ holding the cell');

    await _tap(tester, 'shell-tab-home');
    expect(_key('map-event-2-2'), findsOneWidget);
    await _tap(tester, 'turn-ribbon-T1');
    expect(_key('map-event-2-2'), findsNothing, reason: 'it happens on T2');
  });

  testWidgets('a place shows the icon of its kind, picked in the editor', (tester) async {
    final db = await _bootWithMap(tester, _smallWorld);
    String iconOf(String place) => tester
        .widget<MapMedallion>(find.descendant(of: _key(place), matching: find.byType(MapMedallion)))
        .name;
    expect(iconOf('map-place-7-1'), 'place_landmark', reason: 'nothing in the name tells');

    // Terrain facts already on the cell must survive the choice.
    await db.customStatement(
        'UPDATE map_cells SET metadata = \'{"elevation":12}\' WHERE q = 7 AND r = 1');
    await _tap(tester, 'shell-tab-maps');
    final container = ProviderScope.containerOf(tester.element(find.byType(AppShell)));
    container.read(selectedMapIdProvider.notifier).state = 1;
    container.read(selectedCellProvider.notifier).state = (q: 7, r: 1);
    await _pumpFor(tester);
    await _tap(tester, 'cell-place-kind-7-1');
    await tester.tap(find.text('Ruines').last);
    await _pumpFor(tester);

    final row = await db
        .customSelect('SELECT metadata FROM map_cells WHERE q = 7 AND r = 1')
        .getSingle();
    expect(jsonDecode(row.read<String>('metadata')), {'elevation': 12, 'place_kind': 'ruins'});
    await _tap(tester, 'shell-tab-home');
    expect(iconOf('map-place-7-1'), 'place_ruins');
  });

  testWidgets('the GM imports an icon for a whole kind, then one for a single place',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('aurelm_icon_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final image = img.Image(width: 300, height: 200);
    img.fill(image, color: img.ColorRgb8(200, 30, 200));
    final file = File('${dir.path}/embleme.png')..writeAsBytesSync(img.encodePng(image));
    FilePicker.platform = _FakeFilePicker(file.path);

    final db = await _bootWithMap(tester, _smallWorld);
    // Whether a marker is drawn from an imported image rather than a built-in one.
    bool isCustom(String marker) => tester
        .widgetList<Image>(find.descendant(of: _key(marker), matching: find.byType(Image)))
        .any((i) => i.image is MemoryImage);
    expect(isCustom('map-event-3-4'), isFalse);

    await _tap(tester, 'shell-tab-maps');
    await tester.tap(find.text('Assets'));
    await _pumpFor(tester);
    await _tap(tester, 'map-icons-open');
    await _tap(tester, 'map-icon-battle');
    await _tap(tester, 'asset-picker-import');
    await _tap(tester, 'asset-import-pick');
    await _tap(tester, 'asset-import-save');
    expect(_key('map-icon-restore-battle'), findsOneWidget);
    await _tap(tester, 'map-icons-close');
    await _tap(tester, 'shell-tab-home');
    expect(isCustom('map-event-3-4'), isTrue, reason: 'a battle');
    expect(isCustom('map-event-4-6'), isFalse, reason: 'a disaster keeps its own icon');

    // Now one place, reusing the image already in the library.
    await _tap(tester, 'shell-tab-maps');
    final container = ProviderScope.containerOf(tester.element(find.byType(AppShell)));
    container.read(selectedMapIdProvider.notifier).state = 1;
    container.read(selectedCellProvider.notifier).state = (q: 7, r: 1);
    await _pumpFor(tester);
    await _tap(tester, 'cell-place-icon');
    final asset = await db.customSelect('SELECT id FROM map_assets').getSingle();
    await _tap(tester, 'asset-picker-${asset.read<int>('id')}');
    await _tap(tester, 'shell-tab-home');
    expect(isCustom('map-place-7-1'), isTrue);
    expect(isCustom('map-place-2-2'), isFalse, reason: 'the other places keep theirs');

    // Deleting the image from the library brings the built-in icons back.
    await db.mapDao.deleteAsset(asset.read<int>('id'));
    await _pumpFor(tester);
    expect(isCustom('map-event-3-4'), isFalse);
    expect(isCustom('map-place-7-1'), isFalse);
    expect(_key('map-overlay-error'), findsNothing);
  });

  testWidgets('markers follow zoom and pan, keep their size, stay clickable', (tester) async {
    await _bootWithMap(tester, _smallWorld);
    final marker = _key('map-event-3-4');
    final other = _key('map-event-4-6');
    expect(marker, findsOneWidget);
    final size = tester.getSize(marker);
    final gap = (tester.getCenter(other) - tester.getCenter(marker)).distance;

    // Wheel ON the marker: it must not shield the map from the zoom.
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(tester.getCenter(marker)));
    for (var i = 0; i < 2; i++) {
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -60)));
      await _pumpFor(tester, frames: 2);
    }
    final zoomedGap = (tester.getCenter(other) - tester.getCenter(marker)).distance;
    expect(zoomedGap, greaterThan(gap * 1.4), reason: 'the wheel zooms the map');
    expect(tester.getSize(marker), size, reason: 'a marker does not grow with the map');

    // Drag from a marker too, for the same reason.
    final before = tester.getCenter(marker);
    await tester.dragFrom(before, const Offset(90, -60));
    await _pumpFor(tester);
    final moved = tester.getCenter(marker) - before;
    expect(moved.dx, greaterThan(40));
    expect(moved.dy, lessThan(-20));
    expect(_key('map-event-card'), findsNothing, reason: 'a drag is not a click');

    await _tap(tester, 'map-event-3-4');
    expect(_key('map-event-item-1'), findsOneWidget);
  });

  testWidgets('a full 200 x 150 grid loads only the cells that carry something',
      (tester) async {
    final db = await _bootWithMap(tester, const [
      'INSERT INTO map_maps (id, name, image_path, grid_type, grid_cols, grid_rows, created_at) '
          "VALUES (1, 'Grand monde', 'monde.png', 'square', 200, 150, '2024-01-01')",
      '''
      WITH RECURSIVE n(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < 29999)
      INSERT INTO map_cells (map_id, q, r, metadata, controlling_civ_id)
      SELECT 1, i % 200, i / 200, '{"elements": []}',
             CASE WHEN i % 200 < 20 AND i / 200 < 10 THEN 1 END
      FROM n
      ''',
      'UPDATE map_cells SET entity_id = 3 WHERE q = 60 AND r = 70',
      'INSERT INTO map_cell_events (id, map_id, q, r, turn_id, description, event_type) VALUES '
          "(1, 1, 90, 60, 2, 'Bataille des plaines.', 'battle')",
    ]);

    final cells = await db.customSelect('SELECT COUNT(*) AS n FROM map_cells WHERE map_id = ?',
        variables: [Variable.withInt(1)]).getSingle();
    expect(cells.read<int>('n'), 30000);
    final repo = MapOverlayRepository(db);
    expect(await repo.watchPlaces(1).first, hasLength(1));
    expect(await repo.watchTerritories(1).first, hasLength(200));

    await _tap(tester, 'map-event-90-60');
    expect(find.text('Bataille des plaines.'), findsOneWidget);
    await _tap(tester, 'map-place-60-70');
    expect(inPanel(find.byType(EntityDetailScreen)), findsOneWidget);
  });
}
