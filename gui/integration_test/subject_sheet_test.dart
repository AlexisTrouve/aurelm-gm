// E2E — the subject ("intrigue") sheet in the shell's panel: every action the GM
// has on a subject, driven through the real app with stable keys.
//
// WHAT: reads the summary, options and resolutions, then favourites, locks, closes,
// edits, writes notes and follows the turns; each step is checked in the DB or on
// the screen it leads to, not just by "the tap worked".
// WHY: the sheet was rebuilt on the entity sheet's model; this is the guard that no
// function got lost, and that nothing overflows at the panel's narrowest (440 px).
// HOW: each test works on its own COPY of the fixture, completed with the options
// and resolutions the fixture lacks. Only the bot's trash route is faked.
// Fixed-frame pumping, never pumpAndSettle (periodic bot-health timer).
import 'dart:io';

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
import 'package:aurelm_gui/providers/trash_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/subjects/subject_browser_screen.dart';
import 'package:aurelm_gui/screens/subjects/subject_detail_screen.dart';
import 'package:aurelm_gui/screens/timeline/turn_detail_screen.dart';
import 'package:aurelm_gui/services/trash_service.dart';
import 'package:aurelm_gui/services/update_service.dart';

final _fixtureDb = '${Directory.current.path}/integration_test/fixtures/e2e.db';

/// Records what the app sends to the trash; the bot itself is not running.
class _FakeTrash extends TrashService {
  _FakeTrash() : super(port: 0);
  final moved = <(String, int)>[];

  @override
  Future<({int trashId, String label})> moveToTrash(String table, int id) async {
    moved.add((table, id));
    return (trashId: 1, label: 'Note');
  }
}

/// Subject 1: open, asked by the GM, three options and one weak guess.
/// Subject 2: resolved on T5 by its second option, after a discarded attempt.
const _seed = [
  'INSERT INTO turn_turns (id, civ_id, turn_number, title, summary, raw_message_ids, '
      "turn_type, created_at) VALUES (4, 1, 5, 'Le retour des barques', "
      "'Les barques reviennent.', '[\"m4\"]', 'standard', '2024-01-01T00:00:00')",
  'INSERT INTO subject_options (id, subject_id, option_number, label, description, is_libre) VALUES '
      "(11, 1, 1, 'Ouvrir une carrière', 'Beaucoup de bras, vite.', 0), "
      "(12, 1, 2, 'Garder le secret', NULL, 0), "
      "(13, 1, 3, 'Autre idée', NULL, 1), "
      "(21, 2, 1, 'Remonter à pied', NULL, 0), "
      "(22, 2, 2, 'Construire des barques', 'Plus lent, plus sûr.', 0)",
  'INSERT INTO subject_resolutions (id, subject_id, resolved_by_turn_id, chosen_option_id, '
      'resolution_text, source_quote, is_libre, confidence, created_at) VALUES '
      "(31, 1, 4, NULL, 'Le joueur pense à autre chose.', NULL, 1, 0.45, '2024-01-01'), "
      "(41, 2, 2, 21, 'Une marche est évoquée.', NULL, 0, 0.3, '2024-01-01'), "
      "(42, 2, 4, 22, 'Les barques sont mises à l''eau.', 'Nous partons en barque.', "
      "0, 0.9, '2024-01-01')",
  "UPDATE subject_subjects SET tags = '[\"economique\",\"exploration\"]' WHERE id = 2",
];

Future<void> _pumpFor(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Boots the app on a private, completed copy of the fixture; returns the app's DB.
Future<AurelmDatabase> _boot(WidgetTester tester,
    {Size size = const Size(1600, 1000), String theme = 'dark', _FakeTrash? trash}) async {
  final dir = Directory.systemTemp.createTempSync('aurelm_subject_');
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
        if (trash != null) trashServiceProvider.overrideWithValue(trash),
      ],
      child: const AurelmApp(),
    ),
  );
  await _pumpFor(tester, frames: 20);
  final db = ProviderScope.containerOf(tester.element(find.byType(AppShell)))
      .read(databaseProvider)!;
  await _run(db, _seed);
  return db;
}

Future<void> _run(AurelmDatabase db, List<String> statements) async {
  for (final sql in statements) {
    await db.customStatement(sql);
  }
  db.markTablesUpdated(db.allTables);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _inSheet(Finder f) =>
    find.descendant(of: find.byType(SubjectDetailScreen).last, matching: f);

Finder _in(String key, Finder f) => find.descendant(of: _key(key), matching: f);

Future<void> _tap(WidgetTester tester, Finder f, {int frames = 8}) async {
  expect(f, findsOneWidget);
  await tester.ensureVisible(f);
  await _pumpFor(tester, frames: 2);
  await tester.tap(f);
  await _pumpFor(tester, frames: frames);
}

/// Picks [label] in the edit form's [field] drop-down.
Future<void> _choose(WidgetTester tester, String field, String label) async {
  await _tap(tester, _key('subject-edit-$field'));
  // The open menu is painted after (above) the field, which may show the same text.
  await tester.tap(find.text(label).last);
  await _pumpFor(tester, frames: 4);
}

Future<void> _open(WidgetTester tester, int id) async {
  GoRouter.of(tester.element(find.byType(AppShell))).push('/subjects/$id');
  await _pumpFor(tester);
}

Future<Object?> _value(AurelmDatabase db, String sql) async =>
    (await db.customSelect(sql).getSingle()).data.values.first;

Future<Object?> _column(AurelmDatabase db, int id, String column) =>
    _value(db, 'SELECT $column FROM subject_subjects WHERE id = $id');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('an open subject says who waits for whom, and closes back to the list',
      (tester) async {
    await _boot(tester);
    await _tap(tester, _key('shell-tab-subjects'));
    await tester.tap(find
        .descendant(
            of: find.byType(SubjectBrowserScreen),
            matching: find.text('Exploiter la Pierre Chantante ?'))
        .first);
    await _pumpFor(tester);

    expect(_inSheet(find.text('Exploiter la Pierre Chantante ?')), findsOneWidget);
    expect(_inSheet(find.text('Ouverte')), findsOneWidget);
    expect(_inSheet(find.text("Choix  ·  Val d'Ambre")), findsOneWidget);
    expect(_inSheet(find.text('MJ → PJ')), findsOneWidget);
    expect(_inSheet(find.text('Le MJ attend la réponse du joueur')), findsOneWidget);
    expect(_inSheet(find.text("Le MJ propose d'industrialiser la Pierre Chantante.")),
        findsOneWidget);
    // Nothing is decided yet: the best attempt is a guess, and no outcome shows.
    expect(_key('subject-outcome-turn'), findsNothing);
    expect(_in('subject-option-13', find.text('Pressentie')), findsOneWidget);
    expect(_in('subject-option-13', find.text('réponse libre')), findsOneWidget);
    expect(_inSheet(find.text('Tentatives de résolution')), findsOneWidget);
    expect(tester.widget<Text>(_key('resolution-count')).data, '1');
    expect(_inSheet(find.text('Retenue')), findsNothing);

    await _tap(tester, _key('subject-back'));
    expect(find.byType(SubjectDetailScreen), findsNothing);
    expect(find.byType(SubjectBrowserScreen), findsOneWidget);
  });

  testWidgets('a resolved subject shows its options, the retained one and its turn',
      (tester) async {
    final db = await _boot(tester);
    await _open(tester, 2);
    expect(_inSheet(find.text('Résolue')), findsOneWidget);
    expect(_inSheet(find.text('PJ → MJ')), findsOneWidget);
    expect(_inSheet(find.text('Le MJ a répondu au joueur')), findsOneWidget);
    // Stored without accent, shown with it.
    expect(_inSheet(find.text('économique')), findsOneWidget);

    expect(_in('subject-option-22', find.text('Plus lent, plus sûr.')), findsOneWidget);
    expect(_in('subject-option-22', find.text('Retenue au T5')), findsOneWidget);
    expect(_in('subject-option-21', find.textContaining('Retenue')), findsNothing);

    expect(_inSheet(find.text('Résolutions')), findsOneWidget);
    expect(tester.widget<Text>(_key('resolution-count')).data, '2');
    expect(_in('resolution-42', find.text('Confiance 90\u00A0%')), findsOneWidget);
    expect(_in('resolution-42', find.text('Retenue')), findsOneWidget);
    expect(_in('resolution-42', find.text('Construire des barques')), findsOneWidget);
    expect(_in('resolution-41', find.text('Confiance 30\u00A0%')), findsOneWidget);
    expect(_in('resolution-41', find.text('Retenue')), findsNothing);

    // Quotes: a resolution's is folded, the subject's own is open.
    expect(find.text('Nous partons en barque.'), findsNothing);
    await _tap(tester, _in('resolution-quote-42', find.text('Extrait du tour')));
    expect(find.text('Nous partons en barque.'), findsOneWidget);
    expect(find.text('Nous suivons la crête nord.'), findsOneWidget);
    await _tap(tester, _in('subject-quote', find.text('Extrait du tour')));
    expect(find.text('Nous suivons la crête nord.'), findsNothing);

    // The two remaining statuses, a GM-made subject without turn or attempt.
    await _run(db, [
      'DELETE FROM subject_resolutions WHERE subject_id = 2',
      "UPDATE subject_subjects SET status = 'superseded', source_turn_id = NULL WHERE id = 2",
    ]);
    await _pumpFor(tester);
    expect(_inSheet(find.text('Remplacée')), findsOneWidget);
    expect(_inSheet(find.text('Ajoutée par le MJ, hors des tours')), findsOneWidget);
    expect(_inSheet(find.text('Aucune résolution détectée')), findsOneWidget);
  });

  testWidgets('every turn chip opens its turn on the right wording', (tester) async {
    await _boot(tester);
    await _open(tester, 2);
    for (final (key, turnId, highlight) in [
      ('subject-source-turn', 1, 'Nous suivons la crête nord.'),
      ('subject-outcome-turn', 4, 'Nous partons en barque.'),
      ('resolution-turn-42', 4, 'Nous partons en barque.'),
      // No quote on this attempt: its text is highlighted instead.
      ('resolution-turn-41', 2, 'Une marche est évoquée.'),
    ]) {
      await _tap(tester, _key(key));
      final turn = tester.widget<TurnDetailScreen>(find.byType(TurnDetailScreen));
      expect((turn.turnId, turn.highlightText), (turnId, highlight), reason: key);
      GoRouter.of(tester.element(find.byType(AppShell))).pop();
      await _pumpFor(tester);
    }
  });

  testWidgets('favourite and GM locks are written and can be undone', (tester) async {
    final db = await _boot(tester);
    await _open(tester, 1);

    Future<Object?> favourites() => _value(db,
        "SELECT COUNT(*) FROM user_favorites WHERE type = 'subject' AND subject_id = 1");
    await _tap(tester, _key('subject-favorite'));
    expect(await favourites(), 1);
    await _tap(tester, _key('subject-favorite'));
    expect(await favourites(), 0);

    const fields = [
      'title', 'direction', 'category', 'status', 'description', 'source_quote', //
    ];
    for (final field in fields) {
      await _tap(tester, _key('gm-locks'));
      await _tap(tester, _key('gm-lock-$field'));
      expect(await db.subjectDao.getGmFields(1), contains(field));
    }
    // No tags on this subject: nothing to protect, the entry is inert.
    await _tap(tester, _key('gm-locks'));
    expect(tester.widget<PopupMenuItem<String>>(_key('gm-lock-tags')).enabled, isFalse);
    // Unlocking asks first; cancelling keeps the lock.
    await _tap(tester, _key('gm-lock-status'));
    await _tap(tester, _key('subject-dialog-cancel'));
    expect(await db.subjectDao.getGmFields(1), fields.toSet());
    await _tap(tester, _key('gm-locks'));
    await _tap(tester, _key('gm-lock-status'));
    await _tap(tester, _key('gm-unlock-confirm'));
    expect(await db.subjectDao.getGmFields(1), fields.toSet()..remove('status'));
    // The other subject has tags: they can be locked.
    await _open(tester, 2);
    await _tap(tester, _inSheet(_key('gm-locks')));
    await _tap(tester, _key('gm-lock-tags'));
    expect(await db.subjectDao.getGmFields(2), {'tags'});
  });

  testWidgets('closing asks, then resolves or abandons', (tester) async {
    final db = await _boot(tester);
    await _open(tester, 1);
    await _tap(tester, _key('subject-close'));
    await _tap(tester, _key('subject-close-resolved'));
    await _tap(tester, _key('subject-dialog-cancel'));
    expect(await _column(db, 1, 'status'), 'open');

    await _tap(tester, _key('subject-close'));
    await _tap(tester, _key('subject-close-resolved'));
    await _tap(tester, _key('subject-close-confirm'));
    expect(await _column(db, 1, 'status'), 'resolved');
    expect(_inSheet(find.text('Le joueur a répondu au MJ')), findsOneWidget);
    // Closed: nothing left to close.
    expect(_key('subject-close'), findsNothing);

    // Reopened from the edit form, then abandoned.
    await _tap(tester, _key('subject-edit'));
    await _choose(tester, 'status', 'Ouverte');
    await _tap(tester, _key('subject-edit-save'));
    expect(await _column(db, 1, 'status'), 'open');
    await _tap(tester, _key('subject-close'));
    await _tap(tester, _key('subject-close-abandoned'));
    await _tap(tester, _key('subject-close-confirm'));
    expect(await _column(db, 1, 'status'), 'abandoned');
    expect(_inSheet(find.text('Abandonnée')), findsOneWidget);
  });

  testWidgets('editing: cancel drops the draft, save writes every field and locks',
      (tester) async {
    final db = await _boot(tester);
    await db.subjectDao.updateGmFields(2, {'category'});
    await _open(tester, 2);
    await _tap(tester, _key('subject-edit'));
    await tester.enterText(_key('subject-edit-title'), 'Brouillon');
    await _tap(tester, _key('subject-edit-cancel'));
    expect(_inSheet(find.text('Cartographier les sentiers')), findsOneWidget);

    await _tap(tester, _key('subject-edit'));
    // An empty title is refused: the form stays.
    await tester.enterText(_key('subject-edit-title'), '  ');
    await _tap(tester, _key('subject-edit-save'));
    expect(_key('subject-edit-save'), findsOneWidget);

    // Tapping « Enregistrer » unfocused this same field: enterText alone would then
    // type into a closed input connection.
    await _tap(tester, _key('subject-edit-title'), frames: 2);
    await tester.enterText(_key('subject-edit-title'), 'Dresser la carte');
    await _choose(tester, 'status', 'Remplacée');
    await _choose(tester, 'direction', 'MJ → PJ');
    await _choose(tester, 'category', 'Demande');
    await tester.ensureVisible(_key('subject-edit-quote'));
    await tester.enterText(_key('subject-edit-description'), 'Une carte précise.');
    await tester.enterText(_key('subject-edit-quote'), 'Il nous faut une carte.');
    await _tap(tester,
        _in('subject-edit-tag-exploration', find.byIcon(Icons.close)));
    await _tap(tester, _key('subject-edit-tag-add'));
    // A tag already set is not offered again.
    expect(_key('subject-tag-option-economique'), findsNothing);
    await _tap(tester, _key('subject-tag-option-social'));
    await _tap(tester, _key('subject-edit-save'));

    expect(await _column(db, 2, 'title'), 'Dresser la carte');
    expect(await _column(db, 2, 'status'), 'superseded');
    expect(await _column(db, 2, 'direction'), 'mj_to_pj');
    expect(await _column(db, 2, 'category'), 'request');
    expect(await _column(db, 2, 'description'), 'Une carte précise.');
    expect(await _column(db, 2, 'source_quote'), 'Il nous faut une carte.');
    expect(await _column(db, 2, 'tags'), '["economique","social"]');
    expect(_inSheet(find.text('Dresser la carte')), findsOneWidget);
    // Earlier locks are kept, the written fields join them.
    expect(await db.subjectDao.getGmFields(2),
        {'category', 'title', 'description', 'tags'});

    // Emptied texts are really cleared.
    await _tap(tester, _key('subject-edit'));
    await tester.enterText(_key('subject-edit-description'), '');
    await tester.enterText(_key('subject-edit-quote'), '');
    await _tap(tester, _key('subject-edit-save'));
    expect(await _column(db, 2, 'description'), isNull);
    expect(await _column(db, 2, 'source_quote'), isNull);
  });

  testWidgets('notes: add, read, edit, pin, send to the trash', (tester) async {
    final trash = _FakeTrash();
    final db = await _boot(tester, trash: trash);
    await _open(tester, 1);
    expect(_inSheet(find.text('Aucune note')), findsOneWidget);

    await _tap(tester, _key('note-add'));
    await tester.enterText(_key('note-title-field'), 'À relancer');
    await tester.enterText(_key('note-content-field'), 'Le joueur hésite.');
    await _tap(tester, _key('note-save'));
    expect(_inSheet(find.text('Le joueur hésite.')), findsOneWidget);
    expect(await _value(db, 'SELECT subject_id FROM notes WHERE id = 1'), 1);

    await _tap(tester, _key('note-1'));
    await _tap(tester, find.text('Important'));
    expect(await _value(db, 'SELECT pinned FROM notes WHERE id = 1'), 1);
    await _tap(tester, find.text('Supprimer'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Supprimer'));
    expect(trash.moved, [('notes', 1)]);

    await _tap(tester, _key('note-1'));
    await _tap(tester, _key('note-edit'));
    await tester.enterText(_key('note-content-field'), 'Il a tranché.');
    await _tap(tester, _key('note-save'));
    expect(_inSheet(find.text('Il a tranché.')), findsOneWidget);
  });

  testWidgets('an unknown subject says so and can be closed', (tester) async {
    await _boot(tester);
    await _open(tester, 999);
    expect(_inSheet(find.text('Intrigue introuvable')), findsOneWidget);
    await _tap(tester, _key('subject-back'));
    expect(find.byType(SubjectDetailScreen), findsNothing);
  });

  // An overflow is a FlutterError, which fails the test by itself; the long data
  // and the 440 px panel are what gives it a chance to happen.
  for (final theme in ['dark', 'light']) {
    testWidgets('no overflow at 440 px with very long content ($theme)', (tester) async {
      final db = await _boot(tester, size: const Size(1100, 760), theme: theme);
      const long = 'Faut-il confier aux Très Anciens Veilleurs du Grand Phare la garde des barques';
      const word = 'Hautesgrèvesdelabrumeinfiniequinefinitjamaisdesétendre';
      await _run(db, [
        "UPDATE subject_subjects SET title = '$long ' || id, description = '$long $word$word', "
            "source_quote = '$word$word $long', "
            "tags = '[\"militaire\",\"politique\",\"economique\",\"$word$word\"]'",
        "UPDATE subject_options SET label = '$word$word ' || id, description = '$long $word$word'",
        "UPDATE subject_resolutions SET resolution_text = '$word$word $long', "
            "source_quote = '$long $word$word'",
        'UPDATE turn_turns SET turn_number = turn_number + 1200',
        "UPDATE civ_civilizations SET name = '$word $word' WHERE id = 1",
        'INSERT INTO notes (subject_id, title, content) VALUES '
            "(1, '$word$word', '$long'), (2, '$word$word', '$long')",
      ]);
      for (final id in [1, 2]) {
        await _open(tester, id);
        expect(tester.getSize(_key('shell-detail-panel')).width, 440);
        await _tap(
            tester,
            _in('resolution-quote-${id == 1 ? 31 : 42}', find.text('Extrait du tour')));
        await tester.ensureVisible(_inSheet(_key('note-add')));
        await _pumpFor(tester, frames: 4);
        await _tap(tester, _inSheet(_key('subject-edit')));
        await tester.ensureVisible(_inSheet(_key('note-add')));
        await _pumpFor(tester, frames: 4);
        // Leave the sheet: the next one must be the only panel on screen.
        await _tap(tester, _key('subject-edit-cancel'));
        await _tap(tester, _key('subject-back'));
      }
    });
  }
}
