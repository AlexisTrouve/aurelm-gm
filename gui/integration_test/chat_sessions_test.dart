// E2E — the list of discussions with the agent, driven through the real app.
//
// WHAT: starts the bot from the offline screen, creates, opens, renames, tags,
// archives, duplicates, deletes and filters discussions; each step is checked on the
// bot's side (call received) and on what the list then shows.
// WHY: the screen was redesigned; this is the guard that no function got lost and
// that nothing overflows in the narrowest window.
// HOW: the bot is a real local HTTP server ([_FakeBot]) holding the discussions in
// memory, so the app's own HTTP client runs. Fixed-frame pumping, never
// pumpAndSettle (periodic bot-health timer).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurelm_gui/app.dart';
import 'package:aurelm_gui/providers/bot_provider.dart';
import 'package:aurelm_gui/providers/database_provider.dart';
import 'package:aurelm_gui/providers/enrollment_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/chat/chat_screen.dart';
import 'package:aurelm_gui/screens/chat/chat_sessions_screen.dart';
import 'package:aurelm_gui/services/bot_service.dart';
import 'package:aurelm_gui/services/key_store.dart';
import 'package:aurelm_gui/services/update_service.dart';

final _fixtureDb = '${Directory.current.path}/integration_test/fixtures/e2e.db';

Map<String, dynamic> _session(String id, String name,
        {int messages = 2, List<String> tags = const [], String? last, bool archived = false}) =>
    {
      'session_id': id,
      'name': name,
      'message_count': messages,
      'tags': [...tags],
      'archived': archived,
      'last_message': last,
    };

/// Stand-in for the bot on its real port. Applies the changes to [sessions] and
/// records every call as "METHOD path?query body".
class _FakeBot {
  // Registered here, in the test body: the start made at launch runs outside the test's
  // zone, where addTearDown throws and the port would stay taken.
  _FakeBot() {
    addTearDown(() async => _server?.close(force: true));
  }

  HttpServer? _server;
  final List<String> calls = [];
  final List<Map<String, dynamic>> sessions = [
    _session('s1', 'Bilan du val', messages: 4, tags: ["Val d'Ambre"], last: 'Merci !'),
    _session('s2', 'New Session', messages: 1),
    _session('s3', 'Vieille affaire', archived: true),
  ];

  /// When true, every change answers 500.
  bool broken = false;

  Future<void> start() async {
    final server = _server = await HttpServer.bind('127.0.0.1', 8473);
    server.listen(_answer);
  }

  (int, Object) _route(HttpRequest r, Map<String, dynamic> body) {
    final path = r.uri.pathSegments;
    if (r.uri.path == '/health') return (200, {'ok': true});
    if (r.uri.path == '/chat/sessions') {
      if (r.method == 'POST') {
        sessions.add(_session('neuf', body['name'] as String, messages: 0));
        return (201, {'session_id': 'neuf'});
      }
      final archived = r.uri.queryParameters['archived'] == 'true';
      final tag = r.uri.queryParameters['tag'];
      return (200, {
        'sessions': [
          for (final s in sessions)
            if (s['archived'] == archived && (tag == null || (s['tags'] as List).contains(tag)))
              s,
        ],
      });
    }
    if (path.length < 3 || path[1] != 'sessions') return (404, const <String, Object>{});
    if (broken && r.method != 'GET') return (500, const <String, Object>{});
    final session = sessions.firstWhere((s) => s['session_id'] == path[2]);
    switch ('${r.method} ${path.skip(3).join('/')}') {
      case 'DELETE ':
        sessions.remove(session);
      case 'POST rename':
        session['name'] = body['name'];
      case 'POST archive':
        session['archived'] = body['archived'];
      case 'POST tags':
        (session['tags'] as List).add(body['tag']);
      case 'POST duplicate':
        sessions.add({...session, 'session_id': 'copie', 'name': '${session['name']} (copie)'});
        return (201, {'session_id': 'copie'});
      case 'GET messages':
        return (200, {'messages': <Object>[]});
    }
    return (200, const <String, Object>{});
  }

  Future<void> _answer(HttpRequest r) async {
    final text = await utf8.decoder.bind(r).join();
    calls.add('${r.method} ${r.uri} $text'.trim());
    final (status, json) =
        _route(r, text.isEmpty ? const {} : jsonDecode(text) as Map<String, dynamic>);
    r.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(json));
    await r.response.close();
  }
}

/// The sealed store, without the OS keyring.
class _FakeKeyStore extends KeyStore {
  @override
  Future<LlmService> readLlmService() async =>
      (baseUrl: 'http://llm.example/v1', model: 'm', apiKey: 'cle');
  @override
  Future<String?> readDiscordToken() async => 'jeton';
  @override
  Future<String?> readOpenRouterKey() async => 'routeur';
}

/// Starts the HTTP stand-in instead of a Python process; can be told to fail.
class _FakeBotService extends BotService {
  _FakeBotService(this.bot);
  final _FakeBot bot;
  bool fails = true;
  Duration takes = const Duration(milliseconds: 600);
  final List<String> startedWith = [];
  final List<String?> secrets = [];
  String? python;

  @override
  Future<bool> start({
    required String dbPath,
    int port = 8473,
    String? pythonPath,
    List<String>? pythonArgs,
    LlmService? llm,
    String? discordToken,
    String? openRouterKey,
  }) async {
    startedWith.add(dbPath);
    secrets
      ..clear()
      ..addAll([llm?.apiKey, discordToken, openRouterKey]);
    python = pythonPath;
    await Future<void>.delayed(takes);
    if (fails) return false;
    await bot.start();
    return true;
  }
}

Future<void> _pumpFor(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Boots the app on the discussions tab.
Future<void> _boot(WidgetTester tester,
    {Size size = const Size(1600, 1000),
    String theme = 'dark',
    bool autoStart = false,
    List<Override> overrides = const []}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues(
      {'aurelm_db_path': _fixtureDb, 'aurelm_theme_mode': theme});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        if (!autoStart) autoStartBotProvider.overrideWith((ref) async {}),
        setupCompleteProvider.overrideWith((ref) async => true),
        updateServiceProvider.overrideWithValue(
            UpdateService(manifestUrl: 'http://127.0.0.1:9/none.json')),
        ...overrides,
      ],
      child: const AurelmApp(),
    ),
  );
  await _pumpFor(tester, frames: 12);
  await tester.tap(_key('shell-tab-chat'));
  // The health probe runs every 5 s.
  await _pumpFor(tester, frames: 26);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder f, {int frames = 8}) async {
  expect(f, findsOneWidget);
  await tester.tap(f);
  await _pumpFor(tester, frames: frames);
}

Future<void> _menu(WidgetTester tester, String id, String action) async {
  await _tap(tester, _key('session-menu-$id'));
  await _tap(tester, _key('session-$action'));
}

Finder _inRow(String id, String text) =>
    find.descendant(of: _key('session-$id'), matching: find.text(text));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('bot offline: says so, a failed start is reported, then the list appears',
      (tester) async {
    final service = _FakeBotService(_FakeBot());
    await _boot(tester, overrides: [
      botServiceProvider.overrideWithValue(service),
      keyStoreProvider.overrideWithValue(_FakeKeyStore()),
    ]);
    expect(find.text('Agent hors ligne'), findsWidgets);
    expect(_key('session-create'), findsNothing, reason: 'nothing can be created offline');

    await _tap(tester, _key('bot-start'), frames: 1);
    expect(find.text('Démarrage en cours…'), findsOneWidget);
    await _pumpFor(tester);
    expect(find.textContaining('Échec du démarrage'), findsOneWidget);

    service.fails = false;
    await _tap(tester, _key('bot-start'), frames: 30);
    expect(service.startedWith, [_fixtureDb, _fixtureDb]);
    expect(service.secrets, ['cle', 'jeton', 'routeur'],
        reason: 'without them the agent starts but cannot answer');
    expect(service.python, isNull, reason: 'the packaged interpreter must be used');
    expect(find.text('Agent en ligne'), findsOneWidget);
    expect(_key('session-s1'), findsOneWidget);
  });

  testWidgets('the start made at launch shows as a start, not as a failure', (tester) async {
    final service = _FakeBotService(_FakeBot())
      ..fails = false
      ..takes = const Duration(seconds: 12);
    await _boot(tester, autoStart: true, overrides: [
      botServiceProvider.overrideWithValue(service),
      keyStoreProvider.overrideWithValue(_FakeKeyStore()),
    ]);
    expect(find.text('Démarrage en cours…'), findsOneWidget);
    expect(find.text('Agent hors ligne'), findsNothing);
    expect(_key('bot-start'), findsNothing, reason: 'a second start would report a failure');

    await _pumpFor(tester, frames: 60);
    expect(find.text('Agent en ligne'), findsOneWidget);
    expect(_key('session-s1'), findsOneWidget);
    expect(service.startedWith, [_fixtureDb]);
  });

  testWidgets('a discussion shows its content and opens', (tester) async {
    final bot = _FakeBot();
    await bot.start();
    await _boot(tester);
    for (final text in ['Bilan du val', 'Merci !', '4 messages', "Val d'Ambre"]) {
      expect(_inRow('s1', text), findsOneWidget, reason: text);
    }
    expect(_inRow('s2', 'Nouvelle discussion'), findsOneWidget,
        reason: "the bot's default name is shown in French");
    expect(_inRow('s2', '1 message'), findsOneWidget);
    expect(_key('session-s3'), findsNothing, reason: 'archived');

    await _tap(tester, _inRow('s1', 'Bilan du val'));
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).initialSessionId, 's1');
    expect(bot.calls, contains('GET /chat/sessions/s1/messages'));

    // And the conversation's own arrow leads back to the list.
    await _tap(tester, _key('chat-back'));
    expect(find.byType(ChatSessionsScreen), findsOneWidget);
    expect(_key('session-s1'), findsOneWidget);
  });

  testWidgets('create: cancel, empty name, then a real one opens', (tester) async {
    final bot = _FakeBot();
    await bot.start();
    await _boot(tester);
    Iterable<String> created() => bot.calls.where((c) => c.startsWith('POST /chat/sessions '));

    await _tap(tester, _key('session-create'));
    await _tap(tester, find.text('Annuler'));
    await _tap(tester, _key('session-create'));
    await _tap(tester, _key('prompt-confirm'));
    expect(_key('prompt-field'), findsOneWidget, reason: 'an empty name is not accepted');
    expect(created(), isEmpty);

    await tester.enterText(_key('prompt-field'), 'Préparer la crue');
    await _tap(tester, _key('prompt-confirm'));
    expect(created(), ['POST /chat/sessions {"name":"Préparer la crue"}']);
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).initialSessionId, 'neuf');
  });

  testWidgets('rename, tag, duplicate and delete reach the bot and the list',
      (tester) async {
    final bot = _FakeBot();
    await bot.start();
    await _boot(tester);

    await _menu(tester, 's1', 'rename');
    await tester.enterText(_key('prompt-field'), 'Bilan revu');
    await _tap(tester, _key('prompt-confirm'));
    expect(bot.calls, contains('POST /chat/sessions/s1/rename {"name":"Bilan revu"}'));
    expect(_inRow('s1', 'Bilan revu'), findsOneWidget);

    await _menu(tester, 's1', 'tag');
    await tester.enterText(_key('prompt-field'), 'urgent');
    await _tap(tester, _key('prompt-confirm'));
    expect(bot.calls, contains('POST /chat/sessions/s1/tags {"tag":"urgent"}'));
    expect(_inRow('s1', 'urgent'), findsOneWidget);

    await _menu(tester, 's1', 'duplicate');
    expect(bot.calls, contains('POST /chat/sessions/s1/duplicate'));
    expect(_inRow('copie', 'Bilan revu (copie)'), findsOneWidget);

    await _menu(tester, 's1', 'delete');
    await _tap(tester, find.text('Annuler'));
    expect(bot.calls.where((c) => c.startsWith('DELETE')), isEmpty);
    await _menu(tester, 's1', 'delete');
    await _tap(tester, _key('confirm-yes'));
    expect(bot.calls, contains('DELETE /chat/sessions/s1'));
    expect(_key('session-s1'), findsNothing);
  });

  testWidgets('archive, look at the archives, restore', (tester) async {
    final bot = _FakeBot();
    await bot.start();
    await _boot(tester);
    await _menu(tester, 's1', 'archive');
    expect(bot.calls, contains('POST /chat/sessions/s1/archive {"archived":true}'));
    expect(_key('session-s1'), findsNothing);

    await _tap(tester, _key('sessions-archived'));
    expect(_key('session-s1'), findsOneWidget);
    expect(_key('session-s3'), findsOneWidget);
    expect(_key('session-s2'), findsNothing);

    await _tap(tester, _key('session-menu-s1'));
    expect(find.text('Désarchiver'), findsOneWidget);
    await _tap(tester, _key('session-archive'));
    expect(bot.calls, contains('POST /chat/sessions/s1/archive {"archived":false}'));
    expect(_key('session-s1'), findsNothing);
    await _tap(tester, _key('sessions-current'));
    expect(_key('session-s1'), findsOneWidget);
  });

  testWidgets('filter by tag, and what an empty list says', (tester) async {
    final bot = _FakeBot();
    await bot.start();
    await _boot(tester);
    await _tap(tester, _key('sessions-tag'));
    await _tap(tester, find.text("Val d'Ambre").last);
    expect(_key('session-s1'), findsOneWidget);
    expect(_key('session-s2'), findsNothing);

    await _tap(tester, _key('sessions-archived'));
    expect(find.text('Aucune discussion archivée'), findsOneWidget);
    expect(find.text("Avec le tag « Val d'Ambre »."), findsOneWidget);

    await _tap(tester, _key('sessions-current'));
    await _tap(tester, _key('sessions-tag'));
    await _tap(tester, find.text('Tous les tags').last);
    expect(_key('session-s2'), findsOneWidget);
  });

  testWidgets('a change the bot refuses is reported, nothing is lost', (tester) async {
    final bot = _FakeBot()..broken = true;
    await bot.start();
    await _boot(tester);
    for (final action in ['archive', 'duplicate']) {
      await _menu(tester, 's1', action);
      expect(find.textContaining("n'a pas pu faire ce changement"), findsOneWidget,
          reason: action);
      ScaffoldMessenger.of(tester.element(find.byType(ChatSessionsScreen))).clearSnackBars();
      await _pumpFor(tester, frames: 3);
      expect(_key('session-s1'), findsOneWidget);
    }
  });

  // An overflow is a FlutterError, which fails the test by itself; the long data and
  // the smallest window the app allows (main.dart) give it a chance to happen.
  for (final theme in ['dark', 'light']) {
    testWidgets('no overflow in the smallest window ($theme)', (tester) async {
      const word = 'Hautesgrèvesdelabrumeinfiniequinefinitjamaisdesétendre';
      final bot = _FakeBot();
      bot.sessions
        ..clear()
        ..add(_session('s1', '$word $word$word',
            messages: 12345, tags: ['$word$word', word, 'court'], last: '$word$word $word'));
      await bot.start();
      await _boot(tester, size: const Size(900, 600), theme: theme);
      expect(_key('session-s1'), findsOneWidget);
      await _tap(tester, _key('sessions-tag'));
      await _tap(tester, find.text('$word$word').last);
      await _menu(tester, 's1', 'rename');
      await _tap(tester, find.text('Annuler'));
      await _tap(tester, _key('sessions-archived'));
      expect(find.text('Aucune discussion archivée'), findsOneWidget);
    });

    testWidgets('no overflow offline in the smallest window ($theme)', (tester) async {
      final service = _FakeBotService(_FakeBot());
      await _boot(tester,
          size: const Size(900, 600),
          theme: theme,
          overrides: [botServiceProvider.overrideWithValue(service)]);
      await _tap(tester, _key('bot-start'));
      expect(find.textContaining('Échec du démarrage'), findsOneWidget);
    });
  }
}
