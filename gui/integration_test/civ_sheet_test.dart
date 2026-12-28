// E2E — the civilization sheet in the shell's panel: every action the GM has on a
// civilization, driven through the real app with stable keys.
//
// WHAT: reads the essentials, manages other names, relations, subjects, entities,
// turns, conversations, notes, the Discord channel and its imports, then deletes;
// each step is checked in the DB, on the bot's side or on the screen it leads to.
// WHY: the sheet was rebuilt from a full page into a narrow column; this is the
// guard that no function got lost and that nothing overflows at 440 px.
// HOW: each test works on its own COPY of the fixture, completed by [_seed]. The
// bot is a real local HTTP server ([_FakeBot]), so the app's own HTTP clients run.
// Fixed-frame pumping, never pumpAndSettle (periodic bot-health timer).
import 'dart:convert';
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
import 'package:aurelm_gui/providers/chat_sessions_provider.dart';
import 'package:aurelm_gui/providers/database_provider.dart';
import 'package:aurelm_gui/providers/enrollment_provider.dart';
import 'package:aurelm_gui/providers/entity_provider.dart';
import 'package:aurelm_gui/providers/subject_provider.dart';
import 'package:aurelm_gui/providers/turn_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/chat/chat_screen.dart';
import 'package:aurelm_gui/screens/chat/chat_sessions_screen.dart';
import 'package:aurelm_gui/screens/civilization/civ_detail_screen.dart';
import 'package:aurelm_gui/screens/civilization/civ_relation_detail_screen.dart';
import 'package:aurelm_gui/screens/civilization/civ_relations_screen.dart';
import 'package:aurelm_gui/screens/entities/entity_browser_screen.dart';
import 'package:aurelm_gui/screens/entities/entity_detail_screen.dart';
import 'package:aurelm_gui/screens/subjects/subject_browser_screen.dart';
import 'package:aurelm_gui/screens/subjects/subject_detail_screen.dart';
import 'package:aurelm_gui/screens/timeline/timeline_screen.dart';
import 'package:aurelm_gui/screens/timeline/turn_detail_screen.dart';
import 'package:aurelm_gui/services/update_service.dart';

final _fixtureDb = '${Directory.current.path}/integration_test/fixtures/e2e.db';

/// Stand-in for the bot on its real port: answers the routes the sheet uses and
/// records every call as "METHOD path?query".
class _FakeBot {
  _FakeBot._(this._server) {
    _server.listen(_answer);
  }

  static Future<_FakeBot> start() async {
    final bot = _FakeBot._(await HttpServer.bind('127.0.0.1', 8473));
    addTearDown(() => bot._server.close(force: true));
    return bot;
  }

  final HttpServer _server;
  final List<String> calls = [];

  /// The app's DB, where trash moves are really applied.
  late AurelmDatabase db;

  /// False until a GM account is designated and the config reloaded.
  bool gmKnown = false;
  int newMessages = 3;
  String word = 'Brume';

  Future<Object?> _route(HttpRequest r, String body) async {
    switch ('${r.method} ${r.uri.path}') {
      case 'GET /health':
        return {'ok': true};
      case 'GET /discord/channels':
        return {
          'channels': [
            {'id': '77', 'name': 'val', 'guild_id': '1', 'guild_name': word},
          ],
        };
      case 'GET /discord/channels/77/pending':
        return {
          'new_messages': newMessages,
          'gm_turns': gmKnown && newMessages > 0 ? 1 : 0,
          'player_turns': newMessages > 0 ? 1 : 0,
          'authors': [
            {'id': '500', 'name': 'Conteur$word', 'is_gm': gmKnown},
            {'id': '501', 'name': 'Joueuse$word', 'is_gm': false},
          ],
          'turns': [
            if (newMessages > 0) ...[
              {'type': 'PJ', 'author': 'Joueuse$word', 'messages': 1, 'preview': 'Nous partons.'},
              {'type': 'MJ', 'author': 'Conteur$word', 'messages': 2, 'preview': 'La nuit tombe.'},
            ],
          ],
        };
      case 'POST /reload-config':
        gmKnown = true;
        return {'ok': true};
      case 'POST /discord/channels/77/sync':
        return {'status': 'started'};
      case 'GET /progress':
        return {'sync_running': false, 'phases': <Object>[]};
      case 'GET /chat/sessions':
        return {
          'sessions': [
            {'session_id': 's1', 'name': 'Bilan du val', 'message_count': 4,
              'last_message': 'Merci !', 'tags': ["Val d'Ambre"]},
            {'session_id': 's2', 'name': 'Préparer la suite', 'message_count': 2},
          ],
        };
      case 'POST /trash/delete':
        final row = jsonDecode(body) as Map<String, dynamic>;
        await db.customStatement('DELETE FROM ${row['table']} WHERE id = ${row['id']}');
        calls.add('trash ${row['table']} ${row['id']}');
        return {'trash_id': 9, 'label': 'Élément'};
      case 'POST /trash/9/restore':
        // Only aliases are restored here; the real snapshot logic is the bot's.
        await db.customStatement(
            "INSERT INTO civ_aliases (id, civ_id, alias_name) VALUES (1, 1, 'Les Ambrins')");
        return {'label': 'Élément'};
    }
    return null;
  }

  Future<void> _answer(HttpRequest r) async {
    final body = await utf8.decoder.bind(r).join();
    calls.add('${r.method} ${r.uri}');
    final json = await _route(r, body);
    r.response
      ..statusCode = json == null ? 404 : 200
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(json ?? const <String, Object>{}));
    await r.response.close();
  }
}

Future<void> _pumpFor(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Rows the shared fixture lacks: summaries, a turn 3, relations both ways, a
/// subject's options and resolution, one other name.
Future<void> _seed(AurelmDatabase db) async {
  for (final sql in [
    "UPDATE turn_turns SET detailed_summary = 'Le val se peuple.' WHERE id = 1",
    "UPDATE turn_turns SET detailed_summary = 'La pierre chante.' WHERE id = 2",
    'INSERT INTO turn_turns (id, civ_id, turn_number, title, raw_message_ids, turn_type, '
        "detailed_summary) VALUES (10, 1, 3, 'Le grand gué', '[]', 'standard', 'Un pont est bâti.')",
    'INSERT INTO civ_relations (id, source_civ_id, target_civ_id, opinion, description, '
        'treaties, last_turn_id) VALUES '
        "(1, 1, 2, 'friendly', 'Un voisinage curieux.', '[\"Pacte du Sel\"]', 2), "
        "(2, 2, 1, 'suspicious', 'Ils gardent leurs distances.', NULL, NULL)",
    'INSERT INTO civ_mentions (source_civ_id, target_civ_id, turn_id, context) '
        "VALUES (1, 2, 2, 'Des voiles au loin.')",
    'INSERT INTO subject_options (subject_id, option_number, label) '
        "VALUES (1, 1, 'Ouvrir une carrière'), (1, 2, 'Attendre')",
    'INSERT INTO subject_resolutions (subject_id, resolved_by_turn_id, resolution_text, '
        "confidence) VALUES (2, 2, 'La carte est dressée.', 0.85)",
    "UPDATE subject_subjects SET tags = '[\"economique\"]' WHERE id = 1",
    "INSERT INTO civ_aliases (id, civ_id, alias_name) VALUES (1, 1, 'Les Ambrins')",
  ]) {
    await db.customStatement(sql);
  }
  db.markTablesUpdated(db.allTables);
}

/// Boots the app on a private, completed copy of the fixture; returns its DB.
Future<AurelmDatabase> _boot(WidgetTester tester,
    {_FakeBot? bot, Size size = const Size(1600, 1000), String theme = 'dark'}) async {
  final dir = Directory.systemTemp.createTempSync('aurelm_civ_');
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
      ],
      child: const AurelmApp(),
    ),
  );
  await _pumpFor(tester, frames: 20);
  final db = _container(tester).read(databaseProvider)!;
  bot?.db = db;
  await _seed(db);
  await _pumpFor(tester, frames: 4);
  return db;
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(AppShell)));

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _inSheet(Finder f) =>
    find.descendant(of: find.byType(CivDetailScreen).last, matching: f);

Future<void> _tap(WidgetTester tester, Finder f, {int frames = 8}) async {
  expect(f, findsOneWidget);
  // Scroll only when needed: a focused text field scrolls itself back into view, and
  // a list in motion ignores taps.
  if (f.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(f);
    await _pumpFor(tester, frames: 2);
  }
  await tester.tap(f);
  await _pumpFor(tester, frames: frames);
}

Future<void> _open(WidgetTester tester, [int id = 1]) async {
  GoRouter.of(tester.element(find.byType(AppShell))).push('/civs/$id');
  await _pumpFor(tester);
}

Future<void> _back(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(AppShell))).pop();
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

  testWidgets('essentials: counts, player, recent history; closes back home',
      (tester) async {
    await _boot(tester);
    await _tap(tester, _key('home-civ-1'));
    expect(_inSheet(find.text("Val d'Ambre")), findsOneWidget);
    expect(_inSheet(find.text('Civilisation  ·  3 tours  ·  5 entités')), findsOneWidget);
    expect(_inSheet(find.text('Joueur : Ombrelin')), findsOneWidget);

    // Newest summary first, the older ones on demand, the whole section foldable.
    expect(_inSheet(find.text('Un pont est bâti.')), findsOneWidget);
    expect(_inSheet(find.text('Le val se peuple.')), findsNothing);
    await _tap(tester, _inSheet(find.text('Voir les 2 tours précédents')));
    expect(_inSheet(find.text('La pierre chante.')), findsOneWidget);
    expect(_inSheet(find.text('Le val se peuple.')), findsOneWidget);
    await _tap(tester, _key('civ-brief-toggle'));
    expect(_inSheet(find.text('Un pont est bâti.')), findsNothing);
    await _tap(tester, _key('civ-brief-toggle'));
    expect(_inSheet(find.text('Un pont est bâti.')), findsOneWidget);

    await _tap(tester, _key('civ-back'));
    expect(find.byType(CivDetailScreen), findsNothing);
    expect(_key('no-map-home'), findsOneWidget);

    // An unknown id says so and still closes.
    await _open(tester, 99);
    expect(_inSheet(find.text('Civilisation introuvable')), findsOneWidget);
    await _tap(tester, _key('civ-back'));
    expect(find.byType(CivDetailScreen), findsNothing);
  });

  testWidgets('other names: add, cancel, lock, unlock, trash and undo', (tester) async {
    final bot = await _FakeBot.start();
    final db = await _boot(tester, bot: bot);
    await _open(tester);
    Future<Object?> aliases() =>
        _value(db, 'SELECT COUNT(*) FROM civ_aliases WHERE civ_id = 1');

    await _tap(tester, _key('civ-alias-add'));
    await tester.enterText(_key('civ-alias-field'), 'Brouillon');
    await _tap(tester, _key('civ-alias-cancel'));
    expect(await aliases(), 1);

    await _tap(tester, _key('civ-alias-add'));
    expect(find.text('Brouillon'), findsNothing);
    await tester.enterText(_key('civ-alias-field'), 'Gens du Val');
    await _tap(tester, _key('civ-alias-save'));
    expect(await aliases(), 2);
    expect(_inSheet(find.text('Gens du Val')), findsOneWidget);

    Future<Object?> lock() => _value(db, 'SELECT gm_lock FROM civ_aliases WHERE id = 1');
    await _tap(tester, _key('civ-alias-lock-1'));
    expect(await lock(), 1);
    await _tap(tester, _key('civ-alias-lock-1'));
    expect(await lock(), 0);

    await _tap(tester,
        find.descendant(of: _key('civ-alias-1'), matching: find.byIcon(Icons.close)));
    expect(bot.calls, contains('trash civ_aliases 1'));
    expect(_key('civ-alias-1'), findsNothing);
    await tester.tap(find.widgetWithText(SnackBarAction, 'Annuler'));
    await _pumpFor(tester);
    expect(_key('civ-alias-1'), findsOneWidget, reason: 'the undo shows on the sheet');
  });

  testWidgets('relations: content, lock, own sheet and factions graph', (tester) async {
    final db = await _boot(tester);
    await _open(tester);
    for (final text in [
      'Favorable',
      'Un voisinage curieux.',
      'Pacte du Sel',
      '1 mention  ·  dernière au tour 2',
      'Méfiant',
      'Ils gardent leurs distances.',
    ]) {
      expect(_inSheet(find.text(text)), findsOneWidget, reason: text);
    }

    Future<Object?> lock() => _value(db, 'SELECT gm_lock FROM civ_relations WHERE id = 1');
    await _tap(tester, _key('civ-relation-lock-1'));
    expect(await lock(), 1);
    await _tap(tester, _key('civ-relation-lock-1'));
    expect(await lock(), 0);

    await _tap(tester, _key('civ-relation-2'));
    expect(
        tester
            .widget<CivRelationDetailScreen>(find.byType(CivRelationDetailScreen))
            .relationId,
        2);
    await _back(tester);
    await _tap(tester, _key('civ-relations'));
    expect(tester.widget<CivRelationsScreen>(find.byType(CivRelationsScreen)).focusCivId, 1);
  });

  testWidgets('subjects: counts, details, favourite, sheet, filtered browser',
      (tester) async {
    final db = await _boot(tester);
    // Another civ's subject, which "Tout voir" must leave out.
    await db.customStatement(
        'INSERT INTO subject_subjects (civ_id, source_turn_id, direction, title, category, '
        'status, created_at, updated_at) '
        "VALUES (2, 3, 'mj_to_pj', 'Accoster ?', 'choice', 'open', '2024', '2024')");
    db.markTablesUpdated(db.allTables);
    await _open(tester);
    for (final text in [
      '1 ouverte  ·  1 résolue',
      'T2  ·  Choix',
      'Ouverte',
      'économique',
      '1. Ouvrir une carrière  ·  2. Attendre',
      'T1  ·  Initiative',
      'Résolue · fiable à 85 %',
      'La carte est dressée.',
    ]) {
      expect(_inSheet(find.text(text)), findsOneWidget, reason: text);
    }

    Future<Object?> favourites() => _value(db,
        "SELECT COUNT(*) FROM user_favorites WHERE type = 'subject' AND subject_id = 1");
    await _tap(tester, _key('civ-subject-fav-1'));
    expect(await favourites(), 1);
    await _tap(tester, _key('civ-subject-fav-1'));
    expect(await favourites(), 0);

    await _tap(tester, _key('civ-subject-1'));
    expect(tester.widget<SubjectDetailScreen>(find.byType(SubjectDetailScreen)).subjectId, 1);
    await _back(tester);
    await _tap(tester, _key('civ-subjects-all'));
    expect(find.byType(SubjectBrowserScreen), findsOneWidget);
    final shown = _container(tester).read(subjectListProvider).value!;
    expect({for (final s in shown) s.subject.civId}, {1});
  });

  testWidgets('entities: breakdown, sheet, filtered browser', (tester) async {
    await _boot(tester);
    await _open(tester);
    for (final type in ['person', 'technology', 'place', 'caste', 'belief']) {
      expect(find.descendant(of: _key('civ-breakdown-$type'), matching: find.text('1')),
          findsOneWidget);
    }
    expect(find.descendant(of: _key('civ-entity-2'), matching: find.text('Technologie  ·  1 mention')),
        findsOneWidget);

    await _tap(tester, _key('civ-entity-2'));
    expect(tester.widget<EntityDetailScreen>(find.byType(EntityDetailScreen)).entityId, 2);
    await _back(tester);
    await _tap(tester, _key('civ-entities-all'));
    expect(find.byType(EntityBrowserScreen), findsOneWidget);
    final shown = _container(tester).read(entityListProvider).value!;
    expect({for (final e in shown) e.entity.civId}, {1});
  });

  testWidgets('turns: row, sheet, filtered chronicle', (tester) async {
    await _boot(tester);
    await _open(tester);
    expect(find.descendant(of: _key('civ-turn-2'), matching: find.text('2 entités')),
        findsOneWidget);
    await _tap(tester, _key('civ-turn-2'));
    expect(tester.widget<TurnDetailScreen>(find.byType(TurnDetailScreen)).turnId, 2);
    await _back(tester);
    await _tap(tester, _key('civ-turns-all'));
    expect(find.byType(TimelineScreen), findsOneWidget);
    final shown = _container(tester).read(timelineProvider).value!;
    expect({for (final t in shown) t.turn.civId}, {1});
  });

  testWidgets('conversations: open one, or all those of the civilization', (tester) async {
    final bot = await _FakeBot.start();
    await _boot(tester, bot: bot);
    await _open(tester);
    expect(_inSheet(find.text('Merci !')), findsOneWidget);
    expect(_inSheet(find.text('2 messages')), findsOneWidget);
    expect(bot.calls.where((c) => c.startsWith('GET /chat/sessions') && c.contains('tag=Val')),
        isNotEmpty);
    await _tap(tester, _key('civ-session-s1'));
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).initialSessionId, 's1');

    await _open(tester);
    await _tap(tester, _key('civ-sessions-all'));
    expect(find.byType(ChatSessionsScreen), findsOneWidget);
    expect(_container(tester).read(sessionsFilterProvider).selectedTag, "Val d'Ambre");
    // The screen filters on what the bot knows, once it answers its health check.
    await _pumpFor(tester, frames: 24);
    expect(find.text('Bilan du val'), findsOneWidget);

    // A tag that no session carries (any more) used to crash this screen.
    _container(tester).read(sessionsFilterProvider.notifier).state =
        const SessionsFilterState(selectedTag: 'Orpheline');
    await _pumpFor(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Orpheline'), findsOneWidget);
  });

  testWidgets('Discord: link a channel, name the GM, import one turn or all, unlink',
      (tester) async {
    final bot = await _FakeBot.start();
    final db = await _boot(tester, bot: bot);
    await _open(tester);
    expect(_inSheet(find.text('Discord : aucun salon lié')), findsOneWidget);
    expect(_key('civ-sync-check'), findsNothing);

    await _tap(tester, _key('civ-channel-edit'));
    await _tap(tester, _key('civ-channel-77'));
    expect(_inSheet(find.text('Discord : #Brume/val')), findsOneWidget);
    expect(await _value(db, 'SELECT discord_channel_id FROM civ_civilizations WHERE id = 1'),
        '77');

    await _tap(tester, _key('civ-sync-check'));
    expect(_inSheet(find.text('3 messages')), findsOneWidget);
    await _tap(tester, _key('civ-sync-gm-500'));
    final config = jsonDecode(File(
            '${File(_container(tester).read(dbPathProvider)!).parent.path}/aurelm_config.json')
        .readAsStringSync()) as Map<String, dynamic>;
    expect(config['gm_discord_ids'], ['500']);
    expect(config['gm_authors'], contains('ConteurBrume'));
    expect(bot.calls, contains('POST /reload-config'));
    expect(_key('civ-sync-gm-501'), findsNothing, reason: 'a GM is known now');
    expect(_inSheet(find.text('La nuit tombe.')), findsOneWidget);

    // Long pumps: the progress dialog polls the bot every 2 s before closing.
    await _tap(tester, _key('civ-sync-import-1'), frames: 24);
    expect(bot.calls, contains('POST /discord/channels/77/sync?turns=1'));
    expect(find.text('Import de 1 tour : terminé'), findsOneWidget);
    bot.newMessages = 0;
    await _tap(tester, _key('civ-sync-import-all'), frames: 24);
    expect(bot.calls, contains('POST /discord/channels/77/sync'));
    expect(_inSheet(find.text('Aucun nouveau message à importer.')), findsOneWidget);

    await _tap(tester, _key('civ-channel-edit'));
    await _tap(tester, _key('civ-channel-none'));
    expect(await _value(db, 'SELECT discord_channel_id FROM civ_civilizations WHERE id = 1'),
        isNull);
    expect(_inSheet(find.text('Aucun nouveau message à importer.')), findsNothing);
  });

  testWidgets('with the bot off, the Discord actions say why they do nothing',
      (tester) async {
    final db = await _boot(tester);
    await db.civilizationDao.updateCivChannel(1, channelId: '77');
    await _open(tester);
    expect(_inSheet(find.text('Aucune discussion sur cette civilisation')), findsOneWidget);
    expect(_key('civ-sessions-all'), findsNothing);
    expect(_inSheet(find.text('Discord : salon lié')), findsOneWidget);
    await _tap(tester, _key('civ-sync-check'));
    expect(find.textContaining('Bot injoignable'), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.byType(CivDetailScreen))).clearSnackBars();
    await _pumpFor(tester, frames: 4);
    await _tap(tester, _key('civ-channel-edit'));
    expect(find.textContaining('Bot non connecté'), findsOneWidget);
  });

  testWidgets('notes: add, read, edit', (tester) async {
    final db = await _boot(tester);
    await _open(tester);
    await _tap(tester, _key('note-add'));
    await tester.enterText(_key('note-title-field'), 'À surveiller');
    await tester.enterText(_key('note-content-field'), 'Le val manque de bois.');
    await _tap(tester, _key('note-save'));
    expect(await _value(db, 'SELECT civ_id FROM notes WHERE id = 1'), 1);
    expect(_inSheet(find.text('Le val manque de bois.')), findsOneWidget);
    await _tap(tester, _key('note-1'));
    await _tap(tester, _key('note-edit'));
    await tester.enterText(_key('note-content-field'), 'Bois trouvé.');
    await _tap(tester, _key('note-save'));
    expect(_inSheet(find.text('Bois trouvé.')), findsOneWidget);
  });

  testWidgets('deleting asks three times, trashes the civ and closes the sheet',
      (tester) async {
    final bot = await _FakeBot.start();
    final db = await _boot(tester, bot: bot);
    await _open(tester, 2);
    Future<Object?> left() =>
        _value(db, 'SELECT COUNT(*) FROM civ_civilizations WHERE id = 2');
    Future<void> goTo3(String name) async {
      await _tap(tester, _key('civ-delete'));
      await _tap(tester, _key('civ-delete-1'));
      await _tap(tester, _key('civ-delete-2'));
      await tester.enterText(_key('civ-delete-name'), name);
      await _tap(tester, _key('civ-delete-3'));
    }

    await _tap(tester, _key('civ-delete'));
    await _tap(tester, find.widgetWithText(TextButton, 'Annuler'));
    await goTo3('Peuple');
    expect(find.textContaining('Nom incorrect'), findsOneWidget);
    expect(await left(), 1);
    expect(bot.calls.where((c) => c.startsWith('trash')), isEmpty);

    await goTo3('Peuple des Écumes');
    expect(bot.calls, contains('trash civ_civilizations 2'));
    expect(await left(), 0);
    expect(find.byType(CivDetailScreen), findsNothing);
    expect(_key('trash-moved-report'), findsOneWidget);
  });

  // An overflow is a FlutterError, which fails the test by itself; the long data
  // and the 440 px panel are what gives it a chance to happen.
  for (final theme in ['dark', 'light']) {
    testWidgets('no overflow at 440 px with very long content ($theme)', (tester) async {
      const word = 'Hautesgrèvesdelabrumeinfiniequinefinitjamaisdesétendre';
      final bot = await _FakeBot.start()
        ..word = word;
      final db =
          await _boot(tester, bot: bot, size: const Size(1100, 760), theme: theme);
      for (final sql in [
        "UPDATE civ_civilizations SET name = '$word $word' || id, player_name = '$word$word', "
            "discord_channel_id = '77', discord_guild_name = '$word', "
            "discord_channel_name = '$word'",
        "UPDATE turn_turns SET title = '$word$word', summary = '$word $word $word', "
            "detailed_summary = '$word $word$word'",
        "UPDATE entity_entities SET canonical_name = '$word$word' || id",
        "UPDATE subject_subjects SET title = '$word$word', tags = '[\"$word\",\"militaire\"]'",
        "UPDATE subject_options SET label = '$word'",
        "UPDATE civ_relations SET description = '$word$word', treaties = '[\"$word$word\"]'",
        "UPDATE civ_aliases SET alias_name = '$word$word'",
        "INSERT INTO notes (civ_id, title, content) VALUES (1, '$word$word', '$word $word')",
      ]) {
        await db.customStatement(sql);
      }
      db.markTablesUpdated(db.allTables);
      await _open(tester);
      expect(tester.getSize(_key('shell-detail-panel')).width, 440);
      // Unfold what is folded: GM picker, detected turns, alias form.
      await _tap(tester, _key('civ-sync-check'));
      expect(_key('civ-sync-gm-500'), findsOneWidget);
      await _tap(tester, _key('civ-alias-add'));
      for (final key in ['civ-relation-2', 'civ-subject-1', 'civ-breakdown-person', 'note-add']) {
        await tester.ensureVisible(_key(key));
        await _pumpFor(tester, frames: 3);
      }
      expect(_inSheet(find.text('Notes')), findsOneWidget);
    });
  }
}
