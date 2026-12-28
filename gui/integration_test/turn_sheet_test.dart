// E2E — the turn sheet in the shell's panel: every action the GM has on a turn,
// driven through the real app with stable keys.
//
// WHAT: reads both voices, searches (Ctrl+F, next/previous, arrival on a mention),
// follows names and entity tags, favourites, locks, edits, and writes/deletes notes;
// each step is checked in the DB or on the screen it leads to.
// WHY: the sheet was rebuilt from scratch; this is the guard that no function got
// lost, and that nothing overflows at the panel's narrowest (440 px).
// HOW: each test works on its own COPY of the fixture, completed with an invented
// long turn (the fixture has no segments). Only the bot's trash route is faked.
// Fixed-frame pumping, never pumpAndSettle (periodic bot-health timer).
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:aurelm_gui/providers/trash_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/entities/entity_detail_screen.dart';
import 'package:aurelm_gui/screens/timeline/timeline_screen.dart';
import 'package:aurelm_gui/screens/timeline/turn_detail_screen.dart';
import 'package:aurelm_gui/services/trash_service.dart';
import 'package:aurelm_gui/services/update_service.dart';

final _fixtureDb = '${Directory.current.path}/integration_test/fixtures/e2e.db';

/// Stands in for the bot: deletes the row through the app's own connection.
class _FakeTrashService extends TrashService {
  _FakeTrashService(this._ref);

  final Ref _ref;

  @override
  Future<({int trashId, String label})> moveToTrash(String table, int id) async {
    await _ref.read(databaseProvider)!.customStatement('DELETE FROM $table WHERE id = ?', [id]);
    return (trashId: 1, label: '$table #$id');
  }
}

/// Long enough to need several screens; "fanal" appears once here, in bold, far
/// below the fold.
final _gmText = [
  '## La carrière',
  'Les ouvriers dégagent la Pierre Chantante sous la conduite de la **Caste du Vent**.',
  for (var i = 0; i < 14; i++)
    'Jour ${i + 1} : la poussière retombe sur les échafaudages, et chacun compte ce que la '
        'montagne a cédé. Les plus jeunes portent l’eau, les plus vieux écoutent la paroi.',
  '- Creuser plus bas\n- Attendre le dégel',
  'Au sommet brille un **fanal** bleu.',
].join('\n\n');

const _playerText = 'Nous allumons un second fanal et nous attendons le dégel.';

/// Wash behind a match in the dark theme: tells it from the seals' own outlines.
const _markColor = Color(0xFF6B4F14);

Future<void> _pumpFor(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Boots the app on a private copy of the fixture, with turn 2 made a full turn.
Future<AurelmDatabase> _boot(WidgetTester tester,
    {Size size = const Size(1600, 1000), String theme = 'dark'}) async {
  final dir = Directory.systemTemp.createTempSync('aurelm_turn_');
  addTearDown(() {
    // Best-effort: Drift may still hold the file on Windows.
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });
  final path = '${dir.path}/e2e.db';
  File(_fixtureDb).copySync(path);

  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues(
      {'aurelm_db_path': path, 'aurelm_theme_mode': theme});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        autoStartBotProvider.overrideWith((ref) async {}),
        setupCompleteProvider.overrideWith((ref) async => true),
        updateServiceProvider.overrideWithValue(
            UpdateService(manifestUrl: 'http://127.0.0.1:9/none.json')),
        trashServiceProvider.overrideWith(_FakeTrashService.new),
      ],
      child: const AurelmApp(),
    ),
  );
  await _pumpFor(tester, frames: 20);
  final db = ProviderScope.containerOf(tester.element(find.byType(AppShell)))
      .read(databaseProvider)!;

  // Two GM segments: the sheet must read them as one text.
  final cut = _gmText.indexOf('Jour 1 ');
  for (final (order, type, source, content) in [
    (0, 'narrative', 'gm', _gmText.substring(0, cut).trim()),
    (1, 'description', 'gm', _gmText.substring(cut)),
    (2, 'narrative', 'pj', _playerText),
  ]) {
    await db.customStatement(
      'INSERT INTO turn_segments (turn_id, segment_order, segment_type, source, content) '
      'VALUES (2, ?, ?, ?, ?)',
      [order, type, source, content],
    );
  }
  await db.customStatement(
    "UPDATE turn_turns SET turn_type = 'crisis', game_date_end = 'An 14', "
    "summary = 'Un fanal guide les artisans.', thematic_tags = ?, "
    "tech_era = 'neolithique', fantasy_level = 'realiste', "
    "novelty_summary = 'Deux entités nouvelles.', "
    "player_strategy = 'Le joueur temporise.', strategy_tags = ? WHERE id = 2",
    ['["technologie","decouverte"]', '["defense"]'],
  );
  await db.customStatement(
      "UPDATE turn_turns SET thematic_tags = '[\"commerce\"]' WHERE id = 1");
  db.markTablesUpdated(db.allTables);
  await _pumpFor(tester, frames: 2);
  return db;
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _inSheet(Finder f) =>
    find.descendant(of: find.byType(TurnDetailScreen).last, matching: f);

Future<void> _tap(WidgetTester tester, Finder f, {int frames = 8}) async {
  expect(f, findsOneWidget);
  await tester.ensureVisible(f);
  await _pumpFor(tester, frames: 2);
  await tester.tap(f);
  await _pumpFor(tester, frames: frames);
}

GoRouter _router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(AppShell)));

Future<void> _open(WidgetTester tester, int id, {String? highlight}) async {
  _router(tester).push('/turns/$id',
      extra: highlight == null ? null : {'highlight': highlight});
  await _pumpFor(tester);
}

Future<void> _ctrlF(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await _pumpFor(tester, frames: 3);
}

String _count(WidgetTester tester) => tester.widget<Text>(_key('turn-search-count')).data!;

/// True when the paragraph holding [text] is inside the part of the sheet on screen.
bool _onScreen(WidgetTester tester, String text) {
  final view = tester.getRect(find.ancestor(
      of: _key('turn-search-marks'), matching: find.byType(SingleChildScrollView)));
  final line = tester.getRect(_inSheet(find.textContaining(text, findRichText: true)).first);
  return line.top >= view.top && line.bottom <= view.bottom;
}

Future<Map<String, Object?>> _turnRow(AurelmDatabase db, int id) async => (await db
        .customSelect('SELECT * FROM turn_turns WHERE id = ?', variables: [Variable.withInt(id)])
        .getSingle())
    .data;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opens from the chronicle, shows both voices and the analysis, closes back',
      (tester) async {
    await _boot(tester);
    await _tap(tester, _key('shell-tab-timeline'));
    await tester.tap(find
        .descendant(
            of: find.byType(TimelineScreen),
            matching: find.textContaining('guide les artisans'))
        .first);
    await _pumpFor(tester);

    expect(_inSheet(find.text('La découverte de la pierre')), findsOneWidget);
    for (final label in [
      'T2', "Val d'Ambre  ·  2 mentions", 'Crise', 'Période : An 12 → An 14', // facts
      'Résumé', 'Récit du MJ', 'MJ', 'Réponse du joueur', 'Joueur',
      'Analyse', 'technologie', 'découverte', 'néolithique', 'réaliste',
      'Deux entités nouvelles.', 'Le joueur temporise.', 'défense',
      'Entités du tour', 'Notes', 'Aucune note',
    ]) {
      expect(_inSheet(find.text(label)), findsOneWidget, reason: label);
    }
    // Each voice holds its own text, Markdown rendered (no stars, no hashes).
    Finder said(String voice, String text) => find.descendant(
        of: _key('turn-text-$voice'), matching: find.textContaining(text, findRichText: true));
    expect(said('gm', 'La carrière'), findsOneWidget);
    expect(said('gm', 'brille un fanal bleu'), findsOneWidget);
    expect(said('gm', 'Creuser plus bas'), findsOneWidget);
    expect(said('player', 'un second fanal'), findsOneWidget);
    expect(said('player', 'brille'), findsNothing);
    expect(_inSheet(find.textContaining('**', findRichText: true)), findsNothing);
    expect(_inSheet(find.textContaining('##', findRichText: true)), findsNothing);

    await _tap(tester, _key('turn-back'));
    expect(find.byType(TurnDetailScreen), findsNothing);
    expect(find.byType(TimelineScreen), findsOneWidget);
  });

  testWidgets('a turn without text, or gone, still gives a way out', (tester) async {
    final db = await _boot(tester);
    await db.customStatement('UPDATE turn_turns SET title = NULL, summary = NULL WHERE id = 3');
    await _open(tester, 3);
    expect(_inSheet(find.text('Tour 1')), findsOneWidget); // number stands for the title
    expect(_inSheet(find.text('Résumé')), findsNothing);
    expect(_inSheet(find.text('Analyse')), findsNothing);

    // Opened directly (no page underneath): back leads to the chronicle.
    _router(tester).go('/turns/999');
    await _pumpFor(tester);
    expect(find.text('Tour introuvable'), findsOneWidget);
    await _tap(tester, _key('turn-back'));
    expect(find.byType(TimelineScreen), findsOneWidget);
  });

  testWidgets('names in the text and entity tags open the entity', (tester) async {
    await _boot(tester);
    await _open(tester, 2);
    EntityDetailScreen entity() => tester.widget(find.byType(EntityDetailScreen));

    await tester.tapOnText(
        find.textRange.ofSubstring('Pierre Chantante', descendentOf: _key('turn-text-gm')));
    await _pumpFor(tester);
    expect(entity().entityId, 2);
    await _tap(tester, _key('entity-back'));

    // Bold and linked at once.
    await tester.tapOnText(
        find.textRange.ofSubstring('Caste du Vent', descendentOf: _key('turn-text-gm')));
    await _pumpFor(tester);
    expect(entity().entityId, 4);
    await _tap(tester, _key('entity-back'));

    await _tap(tester, _key('turn-entity-4'));
    expect(entity().entityId, 4);
  });

  testWidgets('search: Ctrl+F, count, jump to each match, close', (tester) async {
    await _boot(tester);
    await _open(tester, 2);
    expect(_key('turn-search-field'), findsNothing);
    expect(_onScreen(tester, 'brille un fanal'), isFalse);

    await _ctrlF(tester);
    // Typing goes to the field without a click.
    expect(tester.widget<TextField>(_key('turn-search-field')).focusNode!.hasFocus, isTrue);
    await tester.enterText(_key('turn-search-field'), 'fanal');
    await _pumpFor(tester, frames: 4);
    expect(_count(tester), '1 sur 3'); // summary, GM (in bold), player
    expect(_onScreen(tester, 'Un fanal guide'), isTrue);
    // Three washes, and the outline of the current one.
    expect(_key('turn-search-marks'),
        paints
          ..rrect(color: _markColor)
          ..rrect(style: PaintingStyle.stroke)
          ..rrect(color: _markColor)
          ..rrect(color: _markColor));

    await _tap(tester, _key('turn-search-next'));
    expect(_count(tester), '2 sur 3');
    expect(_onScreen(tester, 'brille un fanal'), isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.done); // Enter
    await _pumpFor(tester, frames: 4);
    expect(_count(tester), '3 sur 3');
    expect(_onScreen(tester, 'un second fanal'), isTrue);
    await _tap(tester, _key('turn-search-next'));
    expect(_count(tester), '1 sur 3'); // wraps
    await _tap(tester, _key('turn-search-previous'));
    expect(_count(tester), '3 sur 3');

    // The section titles are not part of the text.
    await tester.enterText(_key('turn-search-field'), 'récit');
    await _pumpFor(tester, frames: 2);
    expect(_count(tester), 'Aucun résultat');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _pumpFor(tester, frames: 3);
    expect(_key('turn-search-field'), findsNothing);
    expect(_key('turn-search-marks'), isNot(paints..rrect(color: _markColor)));

    // The button does the same, and Ctrl+F still answers afterwards.
    await _tap(tester, _key('turn-search'));
    expect(_key('turn-search-field'), findsOneWidget);
    await _tap(tester, _key('turn-search'));
    expect(_key('turn-search-field'), findsNothing);
    await _ctrlF(tester);
    expect(_key('turn-search-field'), findsOneWidget);
    await _ctrlF(tester);
    expect(_key('turn-search-field'), findsNothing);
  });

  testWidgets('arriving from a mention shows it at once', (tester) async {
    await _boot(tester);
    await _open(tester, 2, highlight: 'bleu');
    expect(tester.widget<TextField>(_key('turn-search-field')).controller!.text, 'bleu');
    expect(_count(tester), '1 sur 1');
    expect(_onScreen(tester, 'fanal bleu'), isTrue);
  });

  testWidgets('favourite and GM locks are written, one lock never drops another',
      (tester) async {
    final db = await _boot(tester);
    await _open(tester, 2);

    Future<int> favourites() async => (await db
            .customSelect("SELECT 1 FROM user_favorites WHERE type = 'turn' AND turn_id = 2")
            .get())
        .length;
    await _tap(tester, _key('turn-favorite'));
    expect(await favourites(), 1);
    await _tap(tester, _key('turn-favorite'));
    expect(await favourites(), 0);

    Future<Set<String>> locks() => db.turnDao.watchGmFields(2).first;
    const fields = [
      'summary', 'game_date_start', 'game_date_end', 'thematic_tags', 'tech_era',
      'fantasy_level', 'novelty_summary', 'player_strategy', 'strategy_tags',
    ];
    for (final (i, field) in fields.indexed) {
      await _tap(tester, _key('gm-locks'));
      await _tap(tester, _key('gm-lock-$field'));
      expect(await locks(), fields.take(i + 1).toSet());
    }
    // Unlocking asks first.
    await _tap(tester, _key('gm-locks'));
    await _tap(tester, _key('gm-lock-tech_era'));
    expect(await locks(), contains('tech_era'));
    await _tap(tester, _key('gm-unlock-confirm'));
    expect(await locks(), {...fields}..remove('tech_era'));
  });

  testWidgets('editing: cancel drops the draft, save writes, locks and keeps the rest',
      (tester) async {
    final db = await _boot(tester);
    await _open(tester, 2);
    await _tap(tester, _key('turn-edit'));
    await tester.enterText(_key('turn-edit-title'), 'Brouillon');
    await _tap(tester, _key('turn-edit-cancel'));
    expect(_inSheet(find.text('La découverte de la pierre')), findsOneWidget);
    expect((await _turnRow(db, 2))['title'], 'La découverte de la pierre');

    await _tap(tester, _key('turn-edit'));
    await tester.enterText(_key('turn-edit-title'), 'La pierre qui chante');
    await tester.enterText(_key('turn-edit-summary'), 'Un chant monte de la carrière.');
    Finder cross(String key) => find.descendant(of: _key(key), matching: find.byIcon(Icons.close));
    await _tap(tester, cross('turn-theme-decouverte'));
    await _tap(tester, _key('turn-theme-add'));
    await _tap(tester, find.text('commerce').last); // a theme used by another turn
    await _tap(tester, cross('turn-orientation-defense'));
    await _tap(tester, _key('turn-orientation-add'));
    await _tap(tester, find.text('exploration').last);
    await _tap(tester, _key('turn-edit-save'));

    expect(_inSheet(find.text('La pierre qui chante')), findsOneWidget);
    expect(_inSheet(find.textContaining('Un chant monte', findRichText: true)), findsOneWidget);
    var row = await _turnRow(db, 2);
    expect(jsonDecode(row['thematic_tags']! as String), ['technologie', 'commerce']);
    expect(jsonDecode(row['strategy_tags']! as String), ['exploration']);
    // Untouched prose survives a save (it used to be erased).
    expect(row['player_strategy'], 'Le joueur temporise.');
    expect(await db.turnDao.watchGmFields(2).first,
        {'summary', 'thematic_tags', 'player_strategy', 'strategy_tags'});

    await _tap(tester, _key('turn-edit'));
    await tester.enterText(_key('turn-edit-strategy'), 'Il cherche des alliés.');
    await _tap(tester, _key('turn-edit-save'));
    row = await _turnRow(db, 2);
    expect(row['player_strategy'], 'Il cherche des alliés.');
    expect(_inSheet(find.text('Il cherche des alliés.')), findsOneWidget);
  });

  testWidgets('notes: add, read, edit, pin, delete to the trash', (tester) async {
    final db = await _boot(tester);
    await _open(tester, 2);
    await _tap(tester, _key('note-add'));
    await tester.enterText(_key('note-title-field'), 'À vérifier');
    await tester.enterText(_key('note-content-field'), 'Qui tient le fanal ?');
    await _tap(tester, _key('note-save'));
    expect(_inSheet(find.text('À vérifier')), findsOneWidget);
    final note = await db.customSelect('SELECT id, turn_id FROM notes').getSingle();
    expect(note.data['turn_id'], 2);
    final id = note.data['id'];

    await _tap(tester, _key('note-$id'));
    await _tap(tester, _key('note-edit'));
    await tester.enterText(_key('note-content-field'), 'Le gardien.');
    await _tap(tester, _key('note-save'));
    expect(_inSheet(find.text('Le gardien.')), findsOneWidget);

    // Editing leaves the first reading window open: the one just opened is on top.
    await _tap(tester, _key('note-$id'));
    await _tap(tester, find.text('Important').last);
    expect((await db.customSelect('SELECT pinned FROM notes').getSingle()).data['pinned'], 1);
    await _tap(tester, find.text('Supprimer').last); // window, then its confirmation
    await _tap(tester, find.widgetWithText(FilledButton, 'Supprimer'));
    expect(await db.customSelect('SELECT 1 FROM notes').get(), isEmpty);
    expect(_key('trash-moved-report'), findsOneWidget);
    expect(_inSheet(find.text('Aucune note')), findsOneWidget);
  });

  // An overflow is a FlutterError, which fails the test by itself; the long data
  // and the 440 px panel are what gives it a chance to happen.
  for (final theme in ['dark', 'light']) {
    testWidgets('no overflow at 440 px with very long content ($theme)', (tester) async {
      final db = await _boot(tester, size: const Size(1100, 760), theme: theme);
      const word = 'Hautesgrèvesdelabrumeinfiniequinefinitjamaisdesétendre';
      for (final sql in [
        "UPDATE turn_turns SET title = '$word $word', summary = '$word$word', "
            "turn_type = '$word', game_date_start = '$word', game_date_end = '$word', "
            "thematic_tags = '[\"$word\",\"technologie\",\"commerce\"]', tech_era = '$word', "
            "novelty_summary = '$word$word', player_strategy = '$word $word', "
            "strategy_tags = '[\"$word\",\"defense\"]' WHERE id = 2",
        "UPDATE civ_civilizations SET name = '$word $word' WHERE id = 1",
        "UPDATE entity_entities SET canonical_name = '$word$word' || id WHERE id IN (2, 4)",
        "INSERT INTO notes (turn_id, title, content) VALUES (2, '$word$word', '$word $word')",
      ]) {
        await db.customStatement(sql);
      }
      await db.customStatement(
        'INSERT INTO turn_segments (turn_id, segment_order, segment_type, source, content) '
        "VALUES (2, 9, 'narrative', 'pj', ?)",
        ['# $word\n\n- $word$word\n\n> $word$word\n\n`$word$word`\n\n'
            '```\n$word$word\n```\n\n| $word | B | C |\n|---|---|---|\n| 1 | $word | 3 |'],
      );
      db.markTablesUpdated(db.allTables);
      await _open(tester, 2, highlight: 'fanal');
      expect(tester.getSize(_key('shell-detail-panel')).width, 440);
      expect(_count(tester), endsWith(' sur 2')); // GM and player; the summary changed
      await tester.enterText(_key('turn-search-field'), 'introuvable');
      await _pumpFor(tester, frames: 2);
      await tester.ensureVisible(_key('note-add'));
      await _pumpFor(tester, frames: 4);
      await _tap(tester, _key('turn-edit'));
      expect(_key('turn-edit-save'), findsOneWidget);
    });
  }
}
