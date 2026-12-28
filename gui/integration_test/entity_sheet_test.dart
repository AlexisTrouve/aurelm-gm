// E2E — the entity sheet in the shell's panel: every action the GM has on an
// entity, driven through the real app with stable keys.
//
// WHAT: opens the sheet from the browser, then favourites, locks, hides, disables,
// edits, writes notes, and follows names, relations and mentions; each step is
// checked in the DB or on the screen it leads to, not just by "the tap worked".
// WHY: the sheet's inside was rebuilt; this is the guard that no function got lost
// in the process, and that nothing overflows at the panel's narrowest (440 px).
// HOW: each test works on its own COPY of the fixture, because these actions write.
// Fixed-frame pumping, never pumpAndSettle (periodic bot-health timer).
import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurelm_gui/app.dart';
import 'package:aurelm_gui/core/navigation/app_shell.dart';
import 'package:aurelm_gui/data/database.dart';
import 'package:aurelm_gui/providers/bot_provider.dart';
import 'package:aurelm_gui/providers/database_provider.dart';
import 'package:aurelm_gui/providers/enrollment_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/entities/entity_browser_screen.dart';
import 'package:aurelm_gui/screens/entities/entity_detail_screen.dart';
import 'package:aurelm_gui/screens/graph/graph_screen.dart';
import 'package:aurelm_gui/screens/timeline/turn_detail_screen.dart';
import 'package:aurelm_gui/services/update_service.dart';

final _fixtureDb = '${Directory.current.path}/integration_test/fixtures/e2e.db';

Future<void> _pumpFor(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Boots the app on a private copy of the fixture and returns the app's own DB.
Future<AurelmDatabase> _boot(WidgetTester tester,
    {Size size = const Size(1600, 1000), String theme = 'dark'}) async {
  final dir = Directory.systemTemp.createTempSync('aurelm_sheet_');
  addTearDown(() {
    // Best-effort: Drift may still hold the file on Windows.
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });
  final db = '${dir.path}/e2e.db';
  File(_fixtureDb).copySync(db);

  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues(
      {'aurelm_db_path': db, 'aurelm_theme_mode': theme});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      // A new key per boot: several boots in one test must not share state.
      key: UniqueKey(),
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        autoStartBotProvider.overrideWith((ref) async {}),
        setupCompleteProvider.overrideWith((ref) async => true),
        updateServiceProvider.overrideWithValue(
            UpdateService(manifestUrl: 'http://127.0.0.1:9/none.json')),
      ],
      child: const AurelmApp(),
    ),
  );
  await _pumpFor(tester, frames: 20);
  return ProviderScope.containerOf(tester.element(find.byType(AppShell)))
      .read(databaseProvider)!;
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _inSheet(Finder f) =>
    find.descendant(of: find.byType(EntityDetailScreen).last, matching: f);

Future<void> _tap(WidgetTester tester, Finder f, {int frames = 8}) async {
  expect(f, findsOneWidget);
  await tester.ensureVisible(f);
  await _pumpFor(tester, frames: 2);
  await tester.tap(f);
  await _pumpFor(tester, frames: frames);
}

Future<void> _open(WidgetTester tester, int id) async {
  GoRouter.of(tester.element(find.byType(AppShell))).push('/entities/$id');
  await _pumpFor(tester);
}

Future<Object?> _value(AurelmDatabase db, String sql, [List<int> args = const []]) async {
  final row = await db
      .customSelect(sql, variables: [for (final a in args) Variable.withInt(a)])
      .getSingleOrNull();
  return row?.data.values.first;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the sheet opens from the browser, in French, and closes back',
      (tester) async {
    await _boot(tester);
    await _tap(tester, _key('shell-tab-entities'));
    await tester.tap(find
        .descendant(
            of: find.byType(EntityBrowserScreen), matching: find.text('Ombrelin'))
        .first);
    await _pumpFor(tester);

    expect(_inSheet(find.text('Ombrelin')), findsOneWidget);
    expect(_inSheet(find.text('Personnage  ·  1 mention')), findsOneWidget);
    expect(_inSheet(find.text("Groupe d'appartenance")), findsOneWidget);
    expect(_inSheet(find.textContaining('member of')), findsNothing);

    await _tap(tester, _key('entity-back'));
    expect(find.byType(EntityDetailScreen), findsNothing);
    expect(find.byType(EntityBrowserScreen), findsOneWidget);
  });

  testWidgets('favourite, hide and GM locks are written and can be undone',
      (tester) async {
    final db = await _boot(tester);
    await _open(tester, 1);

    Future<Object?> favourites() => _value(db,
        "SELECT COUNT(*) FROM user_favorites WHERE type = 'entity' AND entity_id = 1");
    await _tap(tester, _key('entity-favorite'));
    expect(await favourites(), 1);
    await _tap(tester, _key('entity-favorite'));
    expect(await favourites(), 0);

    await _tap(tester, _key('entity-hide'));
    expect(await _value(db, 'SELECT hidden FROM entity_entities WHERE id = 1'), 1);
    expect(_inSheet(find.text('Masquée')), findsOneWidget);
    await _tap(tester, _key('entity-hide'));
    expect(_inSheet(find.text('Masquée')), findsNothing);

    for (final field in ['canonical_name', 'entity_type', 'description']) {
      await _tap(tester, _key('gm-locks'));
      await _tap(tester, _key('gm-lock-$field'));
      expect(await db.entityDao.getGmFields(1), contains(field));
    }
    // No tags on this entity: nothing to protect, the entry is inert.
    await _tap(tester, _key('gm-locks'));
    expect(tester.widget<PopupMenuItem<String>>(_key('gm-lock-tags')).enabled, isFalse);
    // Unlocking asks first.
    await _tap(tester, _key('gm-lock-entity_type'));
    expect(await db.entityDao.getGmFields(1), contains('entity_type'));
    await _tap(tester, _key('gm-unlock-confirm'));
    expect(await db.entityDao.getGmFields(1), {'canonical_name', 'description'});
  });

  testWidgets('disabling asks, retires the entity and closes the sheet',
      (tester) async {
    final db = await _boot(tester);
    await _open(tester, 1);
    await _tap(tester, _key('entity-disable'));
    expect(await _value(db, 'SELECT disabled FROM entity_entities WHERE id = 1'), 0);
    await _tap(tester, _key('entity-disable-confirm'));
    expect(await _value(db, 'SELECT disabled FROM entity_entities WHERE id = 1'), 1);
    expect(find.byType(EntityDetailScreen), findsNothing);

    // Its sheet stays reachable (from « Désactivées ») and undoes it directly.
    await _open(tester, 1);
    expect(_inSheet(find.text('Désactivée')), findsOneWidget);
    await _tap(tester, _key('entity-disable'));
    expect(await _value(db, 'SELECT disabled FROM entity_entities WHERE id = 1'), 0);
  });

  testWidgets('editing: cancel drops the draft, save writes and locks', (tester) async {
    final db = await _boot(tester);
    await _open(tester, 1);
    await _tap(tester, _key('entity-edit'));
    await tester.enterText(_key('entity-edit-name'), 'Brouillon');
    await _tap(tester, _key('entity-edit-cancel'));
    expect(_inSheet(find.text('Ombrelin')), findsOneWidget);

    await _tap(tester, _key('entity-edit'));
    await tester.enterText(_key('entity-edit-name'), 'Ombrelin le Sage');
    await tester.enterText(_key('entity-edit-description'), 'Doyen du val.');
    await _tap(tester, _key('entity-edit-save'));
    expect(_inSheet(find.text('Ombrelin le Sage')), findsOneWidget);
    expect(_inSheet(find.text('Doyen du val.')), findsOneWidget);
    expect(await db.entityDao.getGmFields(1), {'description'});
  });

  testWidgets('notes: add, read, edit', (tester) async {
    await _boot(tester);
    await _open(tester, 1);
    expect(_inSheet(find.text('Aucune note')), findsOneWidget);

    await _tap(tester, _key('note-add'));
    await tester.enterText(_key('note-title-field'), 'À surveiller');
    await tester.enterText(_key('note-content-field'), 'Il cache une dette.');
    await _tap(tester, _key('note-save'));
    expect(_inSheet(find.text('À surveiller')), findsOneWidget);
    expect(_inSheet(find.text('Il cache une dette.')), findsOneWidget);

    await _tap(tester, _key('note-1'));
    await _tap(tester, _key('note-edit'));
    await tester.enterText(_key('note-content-field'), 'Dette réglée.');
    await _tap(tester, _key('note-save'));
    expect(_inSheet(find.text('Dette réglée.')), findsOneWidget);
  });

  testWidgets('names, relations, mentions and graph lead where they say',
      (tester) async {
    await _boot(tester);

    // A former name opens the turn it appeared in, highlighted.
    await _open(tester, 2);
    expect(_inSheet(find.text('T2 : Pierre Vive')), findsOneWidget);
    await _tap(tester, _key('naming-0'));
    TurnDetailScreen turn() => tester.widget(find.byType(TurnDetailScreen));
    expect((turn().turnId, turn().highlightText), (2, 'Pierre Vive'));
    GoRouter.of(tester.element(find.byType(AppShell))).pop();
    await _pumpFor(tester);

    // A mention opens its turn with its own wording highlighted.
    await _tap(tester, _key('mention-3'));
    expect((turn().turnId, turn().highlightText), (2, 'Pierre Chantante'));
    GoRouter.of(tester.element(find.byType(AppShell))).pop();
    await _pumpFor(tester);
    await _tap(tester, _key('mention-turn-2'));
    expect((turn().turnId, turn().highlightText), (2, 'Pierre Chantante'));
    GoRouter.of(tester.element(find.byType(AppShell))).pop();
    await _pumpFor(tester);
    await _tap(tester, _key('entity-back'));

    // A relation opens the other entity's sheet, where it reads the other way.
    await _open(tester, 1);
    await _tap(tester, _key('relation-1'));
    expect(_inSheet(find.text('Caste du Vent')), findsOneWidget);
    expect(_inSheet(find.text('En est membre')), findsOneWidget);

    await _tap(tester, _inSheet(_key('entity-graph')));
    expect(find.byType(GraphScreen), findsOneWidget);
  });

  // An overflow is a FlutterError, which fails the test by itself; the long data
  // and the 440 px panel are what gives it a chance to happen.
  for (final theme in ['dark', 'light']) {
    testWidgets('no overflow at 440 px with very long content ($theme)', (tester) async {
      final db = await _boot(tester, size: const Size(1100, 760), theme: theme);
      const long = "Confrérie des Très Anciens Veilleurs du Grand Phare de l'Estuaire Brumeux";
      const word = 'Hautesgrèvesdelabrumeinfiniequinefinitjamaisdesétendre';
      for (final sql in [
        // The id keeps the two names distinct (unique per civ).
        "UPDATE entity_entities SET canonical_name = '${long.replaceAll("'", "''")} ' || id, "
            "hidden = 1, is_active = 0, tags = '[\"militaire\",\"religieux\",\"politique\","
            "\"economique\",\"culturel\",\"diplomatique\",\"legendaire\",\"$word\"]' "
            'WHERE id IN (1, 4)',
        "INSERT INTO entity_aliases (entity_id, alias, first_seen_turn_id) VALUES "
            "(1, '${long.replaceAll("'", "''")} (ancien nom)', 1), (1, '$word$word', 2)",
        "INSERT INTO notes (entity_id, title, content) VALUES (1, '$word$word', '$word $word')",
        "UPDATE turn_turns SET title = '$word$word' WHERE id = 1",
        "UPDATE civ_civilizations SET name = '$word $word' WHERE id = 1",
      ]) {
        await db.customStatement(sql);
      }
      db.markTablesUpdated(db.allTables);
      await _open(tester, 1);
      expect(tester.getSize(_key('shell-detail-panel')).width, 440);
      // Scroll the whole sheet through the viewport, then the edit form.
      await tester.ensureVisible(_key('note-add'));
      await _pumpFor(tester, frames: 4);
      expect(_inSheet(find.text('Notes')), findsOneWidget);
      await _tap(tester, _key('entity-edit'));
      await _tap(tester, _inSheet(find.text('Ajouter une relation')));
      expect(_key('entity-edit-save'), findsOneWidget);
    });
  }
}
