// E2E — the grimoire shell: top-bar tabs, map stage, map-less home, turn ribbon,
// right-hand detail panel.
//
// WHAT: boots the real AurelmApp on the deterministic fixture DB (same seams as
// app_boot_test.dart: mock prefs → DB path, no bot subprocess, activation forced,
// update check pointed at a dead port) and drives the shell like the GM would.
// WHY a separate file: app_boot_test proves each SCREEN renders; this proves the
// FRAME around them — what the redesign changed — through stable keys
// (`shell-tab-*`, `turn-ribbon-*`, `shell-detail-panel`, `no-map-home`,
// `map-stage-map`), so later visual work cannot silently break navigation.
//
// COMMENT: fixed-frame pumping, never pumpAndSettle (the bot-health poll is a
// periodic timer — the tree never settles).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurelm_gui/app.dart';
import 'package:aurelm_gui/core/navigation/app_shell.dart';
import 'package:aurelm_gui/providers/bot_provider.dart';
import 'package:aurelm_gui/providers/current_turn_provider.dart';
import 'package:aurelm_gui/providers/database_provider.dart';
import 'package:aurelm_gui/providers/enrollment_provider.dart';
import 'package:aurelm_gui/providers/map_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/chat/chat_sessions_screen.dart';
import 'package:aurelm_gui/screens/civilization/civ_detail_screen.dart';
import 'package:aurelm_gui/screens/civilization/civ_relations_screen.dart';
import 'package:aurelm_gui/screens/dashboard/dashboard_screen.dart';
import 'package:aurelm_gui/screens/dashboard/widgets/civ_summary_card.dart';
import 'package:aurelm_gui/screens/entities/entity_browser_screen.dart';
import 'package:aurelm_gui/screens/entities/entity_detail_screen.dart';
import 'package:aurelm_gui/screens/graph/graph_screen.dart';
import 'package:aurelm_gui/screens/map/map_screen.dart';
import 'package:aurelm_gui/screens/settings/settings_screen.dart';
import 'package:aurelm_gui/screens/subjects/subject_browser_screen.dart';
import 'package:aurelm_gui/screens/timeline/timeline_screen.dart';
import 'package:aurelm_gui/services/update_service.dart';

/// Deterministic fixture, built by `integration_test/fixtures/build_fixture.py`
/// (cwd = gui/ under `flutter test`). It has NO map — the map-less baseline.
final _fixtureDb = '${Directory.current.path}/integration_test/fixtures/e2e.db';

Future<void> _pumpFor(WidgetTester tester, {int frames = 16}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Boot the real app on [dbPath] (default: the shared fixture).
Future<void> _boot(WidgetTester tester,
    {String? dbPath, List<Override> overrides = const []}) async {
  // Wide desktop window: labelled tabs + a panel that leaves the map visible.
  await tester.binding.setSurfaceSize(const Size(1600, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({'aurelm_db_path': dbPath ?? _fixtureDb});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        autoStartBotProvider.overrideWith((ref) async {}),
        setupCompleteProvider.overrideWith((ref) async => true),
        updateServiceProvider.overrideWithValue(
            UpdateService(manifestUrl: 'http://127.0.0.1:9/none.json')),
        ...overrides,
      ],
      child: const AurelmApp(),
    ),
  );
  await _pumpFor(tester, frames: 20);
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(AppShell)));

Future<void> _tap(WidgetTester tester, String key, {int frames = 12}) async {
  final f = find.byKey(ValueKey(key));
  expect(f, findsOneWidget, reason: '$key must be on screen');
  await tester.tap(f);
  await _pumpFor(tester, frames: frames);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('map-less base: the centre is the grimoire home, never empty',
      (tester) async {
    await _boot(tester);

    expect(find.byKey(const ValueKey('no-map-home')), findsOneWidget);
    expect(find.byKey(const ValueKey('map-stage-map')), findsNothing);
    // Real content, not a placeholder: the fixture's civs and latest turns.
    expect(find.byKey(const ValueKey('home-civ-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-civ-2')), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('home-civ-1')),
            matching: find.text("Val d'Ambre")),
        findsOneWidget);
    expect(find.byKey(const ValueKey('home-turn-2')), findsOneWidget);
    expect(find.text('La découverte de la pierre'), findsOneWidget);

    // The import entry leads to the map importer (the map editor).
    await _tap(tester, 'home-import-map');
    expect(find.byType(MapScreen), findsOneWidget);
  });

  testWidgets('every top-bar tab opens its screen', (tester) async {
    await _boot(tester);
    final tabs = <String, Finder>{
      'dashboard': find.byType(DashboardScreen),
      'entities': find.byType(EntityBrowserScreen),
      'timeline': find.byType(TimelineScreen),
      'subjects': find.byType(SubjectBrowserScreen),
      'relations': find.byType(CivRelationsScreen),
      'graph': find.byType(GraphScreen),
      'maps': find.byType(MapScreen),
      'chat': find.byType(ChatSessionsScreen),
      'settings': find.byType(SettingsScreen),
    };
    for (final MapEntry(key: id, value: screen) in tabs.entries) {
      await _tap(tester, 'shell-tab-$id');
      expect(screen, findsOneWidget, reason: 'tab $id must open its screen');
    }
    // And back home: the full-frame screens are gone, the stage is the screen.
    await _tap(tester, 'shell-tab-home');
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byKey(const ValueKey('no-map-home')), findsOneWidget);
  });

  testWidgets('the turn ribbon lists the real turns and sets the current turn',
      (tester) async {
    await _boot(tester);
    final container = _container(tester);

    // Fixture turn numbers are {1, 2} (civ 1 has T1+T2, civ 2 has T1): one stop each.
    expect(find.byKey(const ValueKey('turn-ribbon-T1')), findsOneWidget);
    expect(find.byKey(const ValueKey('turn-ribbon-T2')), findsOneWidget);
    expect(find.byKey(const ValueKey('turn-ribbon-T3')), findsNothing);
    expect(container.read(currentTurnProvider), isNull, reason: 'starts in the present');
    expect(find.text('Présent'), findsOneWidget);

    // Top of each stop's line segment: selecting a stop must not break the line.
    double lineTop(int n) => tester
        .getTopLeft(find.descendant(
            of: find.byKey(ValueKey('turn-ribbon-T$n')),
            matching: find.byType(CustomPaint)))
        .dy;

    await _tap(tester, 'turn-ribbon-T2', frames: 4);
    expect(lineTop(2), lineTop(1), reason: 'the ribbon line stays straight');
    expect(container.read(currentTurnProvider), 2);
    expect(find.text('Tour courant : T2'), findsOneWidget);

    await _tap(tester, 'turn-ribbon-T1', frames: 4);
    expect(container.read(currentTurnProvider), 1);

    await _tap(tester, 'turn-ribbon-present', frames: 4);
    expect(container.read(currentTurnProvider), isNull);
    expect(find.text('Présent'), findsOneWidget);
  });

  testWidgets('an entity sheet opens in the right panel over its browser',
      (tester) async {
    await _boot(tester);
    await _tap(tester, 'shell-tab-entities');
    final tile = find.descendant(
      of: find.byType(EntityBrowserScreen),
      matching: find.text('Ombrelin'),
    );
    expect(tile, findsWidgets);
    await tester.tap(tile.first);
    await _pumpFor(tester);

    final panel = find.byKey(const ValueKey('shell-detail-panel'));
    expect(panel, findsOneWidget, reason: 'detail screens dock in the panel');
    expect(find.descendant(of: panel, matching: find.byType(EntityDetailScreen)),
        findsOneWidget);
    // The browser stays mounted behind the panel (pass-through page).
    expect(find.byType(EntityBrowserScreen), findsOneWidget);
    // The panel is narrower than the window: the browser's left side shows.
    expect(tester.getSize(panel).width, lessThan(1600 * 0.5));
  });

  testWidgets('a civ card on the home opens its sheet in the panel, home kept',
      (tester) async {
    await _boot(tester);
    await _tap(tester, 'home-civ-1');
    final panel = find.byKey(const ValueKey('shell-detail-panel'));
    expect(find.descendant(of: panel, matching: find.byType(CivDetailScreen)),
        findsOneWidget);
    expect(find.byKey(const ValueKey('no-map-home')), findsOneWidget,
        reason: 'the stage stays visible behind the panel');
  });

  testWidgets('closing a civ sheet opened from the dashboard returns to the dashboard',
      (tester) async {
    await _boot(tester);
    await _tap(tester, 'shell-tab-dashboard');
    final card = find.byType(CivSummaryCard).first;
    await tester.ensureVisible(card);
    await _pumpFor(tester, frames: 4);
    await tester.tap(card);
    await _pumpFor(tester);

    final panel = find.byKey(const ValueKey('shell-detail-panel'));
    expect(find.descendant(of: panel, matching: find.byType(CivDetailScreen)),
        findsOneWidget);
    expect(find.byType(DashboardScreen), findsOneWidget,
        reason: 'the dashboard stays behind the sheet');

    await tester.tap(find.descendant(of: panel, matching: find.byIcon(Icons.arrow_back)));
    await _pumpFor(tester);
    expect(panel, findsNothing);
    expect(find.byType(DashboardScreen), findsOneWidget,
        reason: 'back must not jump to the map home');
  });

  testWidgets('a failed map read shows the error, not the map-less home',
      (tester) async {
    await _boot(tester, overrides: [
      allMapsProvider.overrideWith((ref) => Stream.error(StateError('boom'))),
    ]);
    expect(find.byKey(const ValueKey('map-stage-error')), findsOneWidget);
    expect(find.byKey(const ValueKey('no-map-home')), findsNothing);
  });

  testWidgets('a base with a map shows the map layer at the centre', (tester) async {
    // Work on a COPY so the shared fixture stays map-less and byte-stable.
    final dir = Directory.systemTemp.createTempSync('aurelm_shell_map_');
    final db = '${dir.path}/e2e_map.db';
    File(_fixtureDb).copySync(db);
    // A small generated image, referenced RELATIVELY (resolved against the DB dir,
    // like real imported maps).
    final image = img.Image(width: 64, height: 32);
    img.fill(image, color: img.ColorRgb8(40, 90, 120));
    File('${dir.path}/monde.png').writeAsBytesSync(img.encodePng(image));

    await _boot(tester, dbPath: db);
    expect(find.byKey(const ValueKey('no-map-home')), findsOneWidget);

    // Insert through the app's own Drift connection so the maps stream refreshes.
    final appDb = _container(tester).read(databaseProvider)!;
    await appDb.customInsert(
      "INSERT INTO map_maps (name, image_path) VALUES ('Monde d''essai', 'monde.png')",
      updates: {appDb.mapMaps},
    );
    await _pumpFor(tester);

    expect(find.byKey(const ValueKey('map-stage-map')), findsOneWidget);
    expect(find.byKey(const ValueKey('map-layer-image')), findsOneWidget);
    expect(find.byKey(const ValueKey('no-map-home')), findsNothing);
    expect(find.text("Monde d'essai"), findsOneWidget, reason: 'floating map legend');
    // Best-effort cleanup: Drift may still hold the file on Windows.
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });
}
