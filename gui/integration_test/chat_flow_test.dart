// E2E net for the chat screen — the SAFETY net that must stay green across the
// chat_screen.dart decomposition (2267-line monolith → components).
//
// WHY this exists: app_boot_test.dart explicitly SKIPS Chat because it needed
// "live-bot HTTP". That is the wrong reason to skip an E2E — the LLM/proxy is not
// the UI under test. Here we fake ONLY the network boundary (ChatService's event
// stream + the sessions service) and drive the REAL ChatScreen with REAL taps and
// key presses. Everything the refactor could break — the notifier wiring, the
// message list, tool cards, the pending spinner, cancel, and the busy-queue — is
// asserted through the rendered widget tree, not read off the source.
//
// WHY pump ChatScreen directly (not the whole app via the nav rail): the target of
// the refactor IS ChatScreen, so the net targets it; it also sidesteps the shell's
// 5s health-poll timer that forces "never pumpAndSettle" elsewhere.
//
// Faked seams (verified against the provider map):
//  - chatServiceProvider        -> _FakeChatService (a test-driven event stream)
//  - chatSessionsServiceProvider -> _FakeSessionsService (empty, offline-tolerant)
//  - botHealthProvider          -> always online, so the input bar is ENABLED
//  - loreLinkTextProvider       -> identity, so assistant bubbles need no DB
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurelm_gui/app.dart';
import 'package:aurelm_gui/core/navigation/app_shell.dart';
import 'package:aurelm_gui/providers/bot_provider.dart';
import 'package:aurelm_gui/providers/chat_provider.dart';
import 'package:aurelm_gui/providers/chat_sessions_provider.dart';
import 'package:aurelm_gui/providers/database_provider.dart';
import 'package:aurelm_gui/providers/enrollment_provider.dart';
import 'package:aurelm_gui/providers/lore_links_provider.dart';
import 'package:aurelm_gui/providers/update_provider.dart';
import 'package:aurelm_gui/screens/chat/chat_screen.dart';
import 'package:aurelm_gui/screens/chat/widgets/chat_answer.dart';
import 'package:aurelm_gui/screens/entities/entity_detail_screen.dart';
import 'package:aurelm_gui/screens/timeline/turn_detail_screen.dart';
import 'package:aurelm_gui/services/chat_service.dart';
import 'package:aurelm_gui/services/chat_sessions_service.dart';
import 'package:aurelm_gui/services/update_service.dart';
import 'package:aurelm_gui/widgets/grimoire/grimoire.dart';

// ---------------------------------------------------------------------------
// Fakes — the ONLY thing mocked is the network boundary.
// ---------------------------------------------------------------------------

/// A ChatService whose stream the TEST drives event-by-event, so intermediate
/// states (a tool pending before its result; loading while a message is queued)
/// are observable between pumps. Each send opens a fresh controller exposed as
/// [current]; closing it ends that turn (and triggers the queue drain).
class _FakeChatService extends ChatService {
  _FakeChatService({this.offer = const ChatModels(models: [], defaultModel: '')})
      : super(port: 0);

  /// What the pickers offer.
  final ChatModels offer;

  /// (model, effort, showThinking) of every message sent.
  final List<(String?, String?, bool)> settings = [];

  /// Every message the screen actually dispatched, in order. Proves what was sent
  /// (and that a queued message was fused and re-sent after the busy turn).
  final List<String> sent = [];
  final List<StreamController<ChatEvent>> _all = [];
  StreamController<ChatEvent>? _current;

  StreamController<ChatEvent> get current => _current!;

  @override
  Stream<ChatEvent> sendMessageStream(
    String message, {
    String? sessionId,
    String? model,
    String? effort,
    bool showThinking = false,
  }) {
    sent.add(message);
    settings.add((model, effort, showThinking));
    final c = StreamController<ChatEvent>();
    _current = c;
    _all.add(c);
    return c.stream;
  }

  @override
  Future<ChatModels> fetchModels() async => offer;

  @override
  void cancel() {}

  /// Close any stream still open — keeps the test from leaking a subscription.
  Future<void> disposeAll() async {
    for (final c in _all) {
      if (!c.isClosed) await c.close();
    }
  }
}

/// Sessions service that never touches the network. Reads return the seeded list;
/// writes are recorded (so the drawer net can assert what the UI actually invoked)
/// but do not hit HTTP. The base class throws on non-200, so every method the drawer
/// can reach is overridden to stay deterministic.
class _FakeSessionsService extends ChatSessionsService {
  _FakeSessionsService(
      {this.seeded = const [], this.stored = const [], this.context = 0, this.compactResult})
      : super(port: 0);

  /// Messages and context size of whatever session is loaded.
  final List<Map<String, dynamic>> stored;
  final int context;

  final List<ChatSessionPreview> seeded;
  /// What POST /compact answers; every call is recorded in [compacted].
  final CompactionResult? compactResult;
  final List<String> compacted = [];
  final List<String> deleted = [];
  final List<String> archived = [];
  final List<String> renamedTo = [];
  final List<String> tagged = [];
  final List<String> untagged = [];
  final List<String> duplicated = [];

  /// "session:first deleted position" of every truncation.
  final List<String> truncated = [];

  @override
  Future<List<ChatSessionPreview>> listSessions(
          {bool archived = false, String? tagFilter}) async =>
      seeded;
  @override
  Future<String> createSession(String name) async => 'new-session';
  @override
  Future<int> getContextSize(String sessionId) async => context;
  @override
  Future<List<Map<String, dynamic>>> getSessionMessages(
          String sessionId) async =>
      stored;
  @override
  Future<void> deleteSession(String sessionId) async => deleted.add(sessionId);
  @override
  Future<void> toggleArchive(String sessionId, bool value) async =>
      archived.add(sessionId);
  @override
  Future<void> renameSession(String sessionId, String newName) async =>
      renamedTo.add(newName);
  @override
  Future<void> addTag(String sessionId, String tag) async => tagged.add(tag);
  @override
  Future<void> removeTag(String sessionId, String tag) async => untagged.add(tag);
  @override
  Future<void> deleteMessages(String sessionId, int fromOrder) async =>
      truncated.add('$sessionId:$fromOrder');
  @override
  Future<String?> duplicateSession(String sessionId) async {
    duplicated.add(sessionId);
    return 'copie';
  }

  @override
  Future<CompactionResult> compactSession(String sessionId) async {
    compacted.add(sessionId);
    return compactResult!;
  }
}

/// Build a session preview with sane defaults.
ChatSessionPreview _session(String id, String name,
        {int messages = 3, List<String> tags = const []}) =>
    ChatSessionPreview(
      sessionId: id,
      name: name,
      messageCount: messages,
      tags: tags,
      archived: false,
      createdAt: '2026-07-01',
      updatedAt: '2026-07-02',
    );

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------

/// Pump a few fixed frames — no pumpAndSettle (a test-driven stream stays open
/// deliberately, and we want to observe frames between events).
Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// Boot just the ChatScreen with the four faked seams. Returns the fake chat
/// service so the test can drive its stream and inspect what was sent. Pass a
/// [sessionsService] to seed the drawer's session list and inspect its writes.
Future<_FakeChatService> _bootChat(WidgetTester tester,
    {_FakeSessionsService? sessionsService,
    bool online = true,
    ChatModels offer = const ChatModels(models: [], defaultModel: '')}) async {
  await tester.binding.setSurfaceSize(const Size(1400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final fake = _FakeChatService(offer: offer);
  addTearDown(fake.disposeAll);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        chatServiceProvider.overrideWithValue(fake),
        chatSessionsServiceProvider
            .overrideWithValue(sessionsService ?? _FakeSessionsService()),
        // Online → input bar enabled (send button + field active).
        botHealthProvider.overrideWith((ref) => Stream.value(online)),
        // Assistant bubbles get their text verbatim; no DB, no isolate.
        loreLinkTextProvider.overrideWith((ref, raw) => raw),
      ],
      child: const MaterialApp(home: ChatScreen()),
    ),
  );
  await _settle(tester);
  return fake;
}

/// Boots the whole app on the fixture DB, with the same faked services, and opens
/// session `s1`: for what needs the router, the lore or the real themes.
Future<void> _bootApp(WidgetTester tester, _FakeSessionsService sessions,
    {Size size = const Size(1600, 1000),
    String theme = 'dark',
    ChatModels offer = const ChatModels(models: [], defaultModel: '')}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({
    'aurelm_db_path': '${Directory.current.path}/integration_test/fixtures/e2e.db',
    'aurelm_theme_mode': theme,
  });
  final prefs = await SharedPreferences.getInstance();
  final fake = _FakeChatService(offer: offer);
  addTearDown(fake.disposeAll);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        autoStartBotProvider.overrideWith((ref) async {}),
        setupCompleteProvider.overrideWith((ref) async => true),
        updateServiceProvider.overrideWithValue(
            UpdateService(manifestUrl: 'http://127.0.0.1:9/none.json')),
        chatServiceProvider.overrideWithValue(fake),
        chatSessionsServiceProvider.overrideWithValue(sessions),
        botHealthProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: const AurelmApp(),
    ),
  );
  await _settle(tester, frames: 60);
  GoRouter.of(tester.element(find.byType(AppShell))).go('/chat', extra: 's1');
  // Long: the lore links are computed in a background isolate.
  await _settle(tester, frames: 60);
}

/// Picks [next] without any system dialog.
class _FakePicker extends FilePicker {
  late File next;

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
      FilePickerResult([
        PlatformFile(name: next.uri.pathSegments.last, path: next.path, size: next.lengthSync()),
      ]);
}

/// Open the sessions drawer through the real hamburger, which only appears once a
/// session is active — so we complete a turn first (Done carries the session id).
Future<void> _openDrawerViaHamburger(
    WidgetTester tester, _FakeChatService fake) async {
  await _type(tester, 'bootstrap');
  await tester.tap(_sendBtn);
  await _settle(tester);
  fake.current.add(TextEvent(content: 'ok'));
  fake.current.add(DoneEvent(sessionId: 's-active', sessionName: 'Session active'));
  await fake.current.close();
  await _settle(tester);

  final hamburger = find.byTooltip('Discussions');
  expect(hamburger, findsOneWidget,
      reason: 'the drawer hamburger appears once a session is active');
  await tester.tap(hamburger);
  await _settle(tester);
}

/// The message input — the only multiline TextField in the chat column.
final _input = find.byType(TextField);

/// The send button (IconButton.filled with the send icon).
final _sendBtn = find.byIcon(Icons.send);

/// Find MarkdownBody-rendered (RichText) assistant text containing [s].
Finder _assistantText(String s) => find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains(s),
      description: 'assistant markdown containing "$s"',
    );

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_input, text);
  await _settle(tester, frames: 2);
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('empty state shows before any message', (tester) async {
    await _bootChat(tester);
    // The hero icon is unique to the empty state.
    expect(find.byIcon(Icons.auto_awesome), findsOneWidget,
        reason: 'a fresh chat must show the empty-state hero');
    expect(find.byType(MarkdownBody), findsNothing);
  });

  testWidgets('sending a message renders the user bubble, a tool card and the answer',
      (tester) async {
    final fake = await _bootChat(tester);

    await _type(tester, 'Les Jonctiens ont-ils du bronze ?');
    await tester.tap(_sendBtn);
    await _settle(tester);

    // The message was dispatched to the service and the user bubble rendered.
    expect(fake.sent, ['Les Jonctiens ont-ils du bronze ?']);
    expect(find.text('Les Jonctiens ont-ils du bronze ?'), findsOneWidget,
        reason: 'the user bubble must show the typed text');
    // Input cleared after send.
    expect(tester.widget<TextField>(_input).controller!.text, '');

    // Drive the streamed turn: a tool call, then the answer, then done.
    fake.current.add(ToolStartEvent(name: 'searchLore', inputSummary: 'bronze'));
    await _settle(tester);
    fake.current.add(ToolResultEvent(
      toolCall: const ToolCallInfo(
        name: 'searchLore',
        inputSummary: 'bronze',
        resultSummary: '0 résultats',
        fullResult: 'Aucune entité bronze.',
      ),
    ));
    await _settle(tester);
    fake.current.add(TextEvent(content: 'Non, aucun bronze attesté chez les Jonctiens.'));
    fake.current.add(DoneEvent(sessionId: 's1', sessionName: 'Bronze', sessionTags: const []));
    await fake.current.close();
    await _settle(tester);

    // The resolved tool call rendered as a card (its manage_search icon).
    expect(find.byIcon(Icons.manage_search), findsOneWidget,
        reason: 'a resolved tool call must render a tool card');
    // The assistant answer rendered (Markdown → RichText).
    expect(_assistantText('aucun bronze attesté'), findsWidgets,
        reason: 'the final answer must render in an assistant bubble');
    // Turn finished → loading indicator gone.
    expect(find.byType(LinearProgressIndicator), findsNothing,
        reason: 'DoneEvent must clear the loading state');
  });

  testWidgets('a tool in flight shows the pending spinner and loading bar',
      (tester) async {
    final fake = await _bootChat(tester);
    await _type(tester, 'question');
    await tester.tap(_sendBtn);
    await _settle(tester);

    // Tool started but not resolved → pending chip spinner + loading bar visible.
    fake.current.add(ToolStartEvent(name: 'timeline', inputSummary: 'T1..T3'));
    await _settle(tester);
    expect(find.byType(CircularProgressIndicator), findsWidgets,
        reason: 'an unresolved tool must show a pending spinner');
    expect(find.byType(LinearProgressIndicator), findsOneWidget,
        reason: 'the turn is still loading');

    // Resolving it removes the pending chip and leaves the tool card.
    fake.current.add(ToolResultEvent(
      toolCall: const ToolCallInfo(
        name: 'timeline',
        inputSummary: 'T1..T3',
        resultSummary: '3 tours',
      ),
    ));
    fake.current.add(DoneEvent(sessionId: 's1'));
    await fake.current.close();
    await _settle(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing,
        reason: 'the pending spinner must clear once the tool resolves');
    expect(find.byIcon(Icons.manage_search), findsOneWidget);
  });

  testWidgets('Escape cancels an in-flight turn', (tester) async {
    final fake = await _bootChat(tester);
    await _type(tester, 'question longue');
    await tester.tap(_sendBtn);
    await _settle(tester);

    // Turn is in flight (a tool started, no answer yet).
    fake.current.add(ToolStartEvent(name: 'deepExplore', inputSummary: '...'));
    await _settle(tester);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    // Press Escape → the notifier cancels, drops the partial, shows "annulée".
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester);

    expect(_assistantText('annulée'), findsWidgets,
        reason: 'cancelling must post the "_Action annulée._" indicator');
    expect(find.byType(LinearProgressIndicator), findsNothing,
        reason: 'cancel must clear the loading state');

    // Close the (cancelled) stream while the notifier is still mounted, so its
    // dangling `await for` doesn't resume and touch state after dispose.
    await fake.current.close();
    await _settle(tester);
  });

  testWidgets('typing while busy queues the message, then it is sent after',
      (tester) async {
    final fake = await _bootChat(tester);
    await _type(tester, 'première question');
    await tester.tap(_sendBtn);
    await _settle(tester);

    // First turn is busy (open stream). Type + send a second message → it queues.
    fake.current.add(ToolStartEvent(name: 'searchLore', inputSummary: 'x'));
    await _settle(tester);
    await _type(tester, 'deuxième question');
    await tester.tap(_sendBtn);
    await _settle(tester);

    // Only the first message has been dispatched; the second is a faded queue bubble.
    expect(fake.sent, ['première question'],
        reason: 'a message typed while busy must NOT be sent immediately');
    expect(find.text('deuxième question'), findsOneWidget,
        reason: 'the queued message must render as a (faded) bubble');

    // Finish the first turn → the queue drains and the second message is sent.
    fake.current.add(TextEvent(content: 'réponse une'));
    fake.current.add(DoneEvent(sessionId: 's1'));
    await fake.current.close();
    await _settle(tester);

    expect(fake.sent, ['première question', 'deuxième question'],
        reason: 'the queued message must be dispatched once the turn finishes');

    // The drain opened a SECOND stream (now `current`); close it while mounted.
    fake.current.add(DoneEvent(sessionId: 's1'));
    await fake.current.close();
    await _settle(tester);
  });

  // -------------------------------------------------------------------------
  // Sessions drawer — the net that gates extracting _buildSessionsDrawer into
  // its own widget. Every wire the extraction could sever is exercised here.
  // -------------------------------------------------------------------------

  testWidgets('drawer opens and lists the seeded sessions', (tester) async {
    final sessions = _FakeSessionsService(
        seeded: [_session('a', 'Alpha'), _session('b', 'Beta', tags: ['Jonction'])]);
    final fake = await _bootChat(tester, sessionsService: sessions);
    await _openDrawerViaHamburger(tester, fake);

    expect(find.text('Discussions'), findsOneWidget, reason: 'drawer header');
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.widgetWithText(InkTag, 'Jonction'), findsOneWidget,
        reason: 'a session tag renders as a tag');
  });

  testWidgets('tapping a session in the drawer switches to it', (tester) async {
    final sessions =
        _FakeSessionsService(seeded: [_session('a', 'Alpha'), _session('b', 'Beta')]);
    final fake = await _bootChat(tester, sessionsService: sessions);
    await _openDrawerViaHamburger(tester, fake);

    await tester.tap(find.text('Beta'));
    await _settle(tester);

    // Drawer closed, the app bar title now shows the picked session's name.
    expect(find.text('Discussions'), findsNothing, reason: 'drawer must close on select');
    expect(find.text('Beta'), findsOneWidget,
        reason: 'the active session name shows in the app bar title');
  });

  testWidgets('"Nouvelle" resets to a fresh empty session', (tester) async {
    final sessions = _FakeSessionsService(seeded: [_session('a', 'Alpha')]);
    final fake = await _bootChat(tester, sessionsService: sessions);
    await _openDrawerViaHamburger(tester, fake);
    // Bootstrap turn left one exchange; the empty-state hero is gone.
    expect(find.byIcon(Icons.auto_awesome), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Nouvelle'));
    await _settle(tester);

    // newSession() cleared the history → empty-state hero is back.
    expect(find.byIcon(Icons.auto_awesome), findsOneWidget,
        reason: 'creating a session must clear the conversation');
  });

  testWidgets('the rename dialog opens and confirms through the service',
      (tester) async {
    final sessions = _FakeSessionsService(seeded: [_session('a', 'Alpha')]);
    final fake = await _bootChat(tester, sessionsService: sessions);
    await _openDrawerViaHamburger(tester, fake);

    // Open the per-session overflow menu, choose Renommer.
    // Scope to the drawer — the app bar ALSO has a more_vert (its overflow menu),
    // and it sits behind the drawer scrim so tapping it would miss anyway.
    await tester.tap(find.descendant(
        of: find.byType(Drawer), matching: find.byIcon(Icons.more_vert)));
    await _settle(tester);
    await tester.tap(find.text('Renommer'));
    await _settle(tester);

    expect(find.text('Renommer la discussion'), findsOneWidget,
        reason: 'the rename dialog must open');
    await tester.enterText(find.byType(TextField).last, 'Alpha renommée');
    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await _settle(tester);

    expect(sessions.renamedTo, ['Alpha renommée'],
        reason: 'confirming must call renameSession on the service');
  });

  testWidgets('deleting a session from the menu calls the service', (tester) async {
    final sessions = _FakeSessionsService(seeded: [_session('a', 'Alpha')]);
    final fake = await _bootChat(tester, sessionsService: sessions);
    await _openDrawerViaHamburger(tester, fake);

    // Scope to the drawer — the app bar ALSO has a more_vert (its overflow menu),
    // and it sits behind the drawer scrim so tapping it would miss anyway.
    await tester.tap(find.descendant(
        of: find.byType(Drawer), matching: find.byIcon(Icons.more_vert)));
    await _settle(tester);
    await tester.tap(find.text('Supprimer'));
    await _settle(tester);
    expect(sessions.deleted, isEmpty, reason: 'it asks first: this cannot be undone');
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await _settle(tester);

    expect(sessions.deleted, ['a'],
        reason: 'the Supprimer menu item must call deleteSession(id)');
  });

  // -------------------------------------------------------------------------
  // Manual compaction — the "Compacter" button.
  // -------------------------------------------------------------------------

  final compactBtn = find.byKey(const ValueKey('chat-compact-button'));

  /// Complete one turn so a session is active (the button needs one).
  Future<void> bootstrapTurn(WidgetTester tester, _FakeChatService fake) async {
    await _type(tester, 'bootstrap');
    await tester.tap(_sendBtn);
    await _settle(tester);
    fake.current.add(TextEvent(content: 'ok'));
    fake.current.add(DoneEvent(sessionId: 's-active', sessionName: 'Session active'));
    await fake.current.close();
    await _settle(tester);
  }

  testWidgets('the compact button is absent until a session exists', (tester) async {
    await _bootChat(tester);
    expect(compactBtn, findsNothing,
        reason: 'nothing to compact before the first turn');
  });

  testWidgets('clicking Compacter compacts the session and reports tokens',
      (tester) async {
    final sessions = _FakeSessionsService(
      compactResult: const CompactionResult(
        compacted: true,
        tokensBefore: 45200,
        tokensAfter: 8100,
        messagesSummarized: 24,
        summary: 'INTENTION DU MJ : vérifier le bronze des Jonctiens',
      ),
    );
    final fake = await _bootChat(tester, sessionsService: sessions);
    await bootstrapTurn(tester, fake);

    expect(compactBtn, findsOneWidget);
    await tester.tap(compactBtn);
    await _settle(tester);

    expect(sessions.compacted, ['s-active'],
        reason: 'the button must call POST /compact for the active session');
    expect(find.text('Historique compacté'), findsOneWidget,
        reason: 'a compaction appends the summary bubble');
    expect(find.textContaining('45.2k → 8.1k tokens'), findsOneWidget,
        reason: 'the SnackBar reports tokens before → after');
  });

  testWidgets('a no-op compaction explains why and adds no summary', (tester) async {
    final sessions = _FakeSessionsService(
      compactResult: const CompactionResult(
        compacted: false,
        reason: 'tooFewMessages',
        tokensBefore: 300,
        tokensAfter: 300,
        messagesSummarized: 0,
      ),
    );
    final fake = await _bootChat(tester, sessionsService: sessions);
    await bootstrapTurn(tester, fake);

    await tester.tap(compactBtn);
    await _settle(tester);

    expect(sessions.compacted, ['s-active']);
    expect(find.text('Historique compacté'), findsNothing,
        reason: 'a no-op must not add a summary bubble');
    expect(find.textContaining('Rien à compacter'), findsOneWidget,
        reason: 'the GM is told why nothing happened');
  });

  // -------------------------------------------------------------------------
  // The rest of the conversation: every other function the GM has on it.
  // -------------------------------------------------------------------------

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> tap(WidgetTester tester, Finder f) async {
    expect(f, findsOneWidget);
    await tester.ensureVisible(f);
    await _settle(tester, frames: 2);
    await tester.tap(f);
    await _settle(tester, frames: 8);
  }

  /// Sends [question] and answers it, optionally with reasoning and a tool call.
  Future<void> turn(WidgetTester tester, _FakeChatService fake, String question,
      String answer, {bool steps = false}) async {
    // Click the field like the GM does. Without it, a field that lost the focus gets
    // the simulated text before its input connection is up, which then resets it.
    await tap(tester, _input);
    await _type(tester, question);
    await tap(tester, _sendBtn);
    if (steps) {
      fake.current.add(ThinkingEvent(content: 'Je cherche la crue.'));
      fake.current.add(ToolResultEvent(
        toolCall: const ToolCallInfo(
          name: 'searchLore',
          inputSummary: 'crue',
          resultSummary: '1 résultat',
          fullResult: 'Crue du tour 2, relevée en entier.',
        ),
      ));
    }
    fake.current.add(TextEvent(content: answer));
    fake.current.add(DoneEvent(sessionId: 's-active', sessionName: 'Crue'));
    await fake.current.close();
    await _settle(tester);
  }

  /// Records what the app copies; the real clipboard needs a desktop session.
  List<String> recordClipboard(WidgetTester tester) {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    return copied;
  }

  testWidgets('model, effort and visible reasoning apply to the next message',
      (tester) async {
    final fake = await _bootChat(tester,
        offer: const ChatModels(
            models: ['petit', 'grand'],
            defaultModel: 'petit',
            efforts: ['low', 'max'],
            defaultEffort: 'low'));
    await tap(tester, key('chat-model'));
    await tap(tester, find.text('grand').last);
    await tap(tester, key('chat-effort'));
    await tap(tester, find.text('Effort maximal').last);
    await tap(tester, key('chat-thinking-toggle'));
    expect(find.text('Raisonnement visible'), findsOneWidget);

    await turn(tester, fake, 'une question', 'une réponse');
    expect(fake.settings, [('grand', 'max', true)]);
    // Reasoning asked for, none received: the answer says why.
    expect(find.textContaining('Réponse directe'), findsOneWidget);
  });

  testWidgets('reasoning and tool results unfold and fold back', (tester) async {
    final fake = await _bootChat(tester);
    await turn(tester, fake, 'la crue ?', 'Au tour 2.', steps: true);
    expect(find.text('Raisonnement'), findsOneWidget);
    expect(find.text('Recherche dans le lore'), findsOneWidget);

    const result = 'Crue du tour 2, relevée en entier.';
    expect(find.text(result), findsNothing);
    await tap(tester, find.text('Recherche dans le lore'));
    expect(find.text(result), findsOneWidget);
    await tap(tester, find.text('Recherche dans le lore'));
    expect(find.text(result), findsNothing);

    // Folded, the reasoning is an excerpt; unfolded, the text appears as well.
    expect(find.text('Je cherche la crue.'), findsOneWidget);
    await tap(tester, find.text('Raisonnement'));
    expect(find.text('Je cherche la crue.'), findsNWidgets(2));
  });

  testWidgets('Enter sends, Shift+Enter does not', (tester) async {
    final fake = await _bootChat(tester);
    await _type(tester, 'par le clavier');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await _settle(tester);
    expect(fake.sent, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(tester);
    expect(fake.sent, hasLength(1));
    fake.current.add(DoneEvent(sessionId: 's1'));
    await fake.current.close();
    await _settle(tester);
  });

  testWidgets('queued messages are taken back one by one: cross, then Escape',
      (tester) async {
    final fake = await _bootChat(tester);
    await _type(tester, 'longue question');
    await tap(tester, _sendBtn);
    for (final text in ['un', 'deux']) {
      await _type(tester, text);
      await tap(tester, _sendBtn);
    }
    expect(find.text('un\ndeux'), findsOneWidget);
    await tap(tester, key('chat-queue-cancel'));
    expect(find.text('un'), findsOneWidget);
    await tester.tap(_input);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester);
    expect(find.text('un'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget,
        reason: 'the running turn itself is not interrupted');
    fake.current.add(DoneEvent(sessionId: 's1'));
    await fake.current.close();
    await _settle(tester);
    expect(fake.sent, ['longue question']);
  });

  testWidgets('quote a message: preview, change of mind, send, unfold', (tester) async {
    final fake = await _bootChat(tester);
    await turn(tester, fake, 'la crue ?', 'Au tour 2.');
    await tap(tester, key('chat-msg-1-quote'));
    expect(key('chat-quote-preview'), findsOneWidget);
    await tap(tester, key('chat-quote-clear'));
    expect(key('chat-quote-preview'), findsNothing);

    await tap(tester, key('chat-msg-1-quote'));
    await turn(tester, fake, 'tu es sûr ?', 'Oui.');
    expect(fake.sent.last, '[Aurelm a écrit :]\n> Au tour 2.\n\ntu es sûr ?');
    expect(key('chat-quote-preview'), findsNothing);
    final card = key('chat-quote');
    expect(find.descendant(of: card, matching: find.text('Au tour 2.')), findsOneWidget);
    await tap(tester, find.descendant(of: card, matching: find.byIcon(Icons.expand_more)));
    expect(find.descendant(of: card, matching: find.text('Au tour 2.')), findsNWidgets(2));
  });

  testWidgets('attach files: remove one, send the other, read its card', (tester) async {
    final dir = Directory.systemTemp.createTempSync('aurelm_chat_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final picker = _FakePicker();
    FilePicker.platform = picker;
    final fake = await _bootChat(tester);
    for (final name in ['brouillon.txt', 'crue.md']) {
      picker.next = File('${dir.path}/$name')..writeAsStringSync('Texte de $name');
      await tap(tester, key('chat-attach'));
    }
    await tap(tester,
        find.descendant(of: key('chat-attachment-0'), matching: find.byIcon(Icons.close)));
    await turn(tester, fake, 'lis ceci', 'Lu.');
    expect(fake.sent, ['lis ceci\n\n[Fichier: crue.md]\nTexte de crue.md']);
    expect(key('chat-attachment-0'), findsNothing);
    await tap(tester, find.text('crue.md'));
    expect(find.text('Texte de crue.md'), findsOneWidget);
  });

  testWidgets('copy: one message, from here (right click), the whole conversation',
      (tester) async {
    final copied = recordClipboard(tester);
    final fake = await _bootChat(tester);
    await turn(tester, fake, 'la crue ?', 'Au tour 2.');
    await tap(tester, key('chat-msg-0-copy'));
    await tap(tester, key('chat-msg-1-copy'));
    await tester.tap(key('chat-msg-1'), buttons: kSecondaryButton);
    await _settle(tester);
    await tap(tester, key('chat-copy-from'));
    await tap(tester, key('chat-menu'));
    await tap(tester, key('chat-copy-all'));
    expect(copied, [
      'la crue ?',
      'Au tour 2.',
      'Assistant:\nAu tour 2.',
      'User:\nla crue ?\n\nAssistant:\nAu tour 2.',
    ]);
  });

  testWidgets('edit, retry and delete a message', (tester) async {
    final sessions = _FakeSessionsService();
    final fake = await _bootChat(tester, sessionsService: sessions);
    await turn(tester, fake, 'la crue ?', 'Au tour 2.');

    await tap(tester, key('chat-msg-0-edit'));
    await tap(tester, find.text('Annuler'));
    expect(fake.sent, hasLength(1));
    await tap(tester, key('chat-msg-0-edit'));
    await tap(tester, key('confirm-yes'));
    await tester.enterText(key('prompt-field'), 'la grande crue ?');
    await tap(tester, key('prompt-confirm'));
    expect(sessions.truncated, ['s-active:0']);
    expect(fake.sent.last, 'la grande crue ?');
    fake.current.add(TextEvent(content: 'Au tour 5.'));
    fake.current.add(DoneEvent(sessionId: 's-active'));
    await fake.current.close();
    await _settle(tester);

    await tap(tester, key('chat-msg-1-retry'));
    expect(fake.sent, ['la crue ?', 'la grande crue ?', 'la grande crue ?']);
    expect(find.text('la grande crue ?'), findsOneWidget, reason: 'not doubled');
    fake.current.add(TextEvent(content: 'Au tour 6.'));
    fake.current.add(DoneEvent(sessionId: 's-active'));
    await fake.current.close();
    await _settle(tester);

    await tap(tester, key('chat-msg-0-delete'));
    await tap(tester, find.text('Annuler'));
    expect(key('chat-msg-0'), findsOneWidget);
    await tap(tester, key('chat-msg-0-delete'));
    await tap(tester, key('confirm-yes'));
    expect(key('chat-msg-0'), findsNothing);
    expect(sessions.truncated, ['s-active:0', 's-active:0', 's-active:0']);
  });

  testWidgets('duplicate the conversation, or only up to a message', (tester) async {
    final sessions = _FakeSessionsService(seeded: [_session('copie', 'Crue (copie)')]);
    final fake = await _bootChat(tester, sessionsService: sessions);
    await turn(tester, fake, 'la crue ?', 'Au tour 2.');
    await tap(tester, key('chat-msg-1-fork'));
    expect(sessions.duplicated, ['s-active']);
    expect(sessions.truncated, ['copie:2'], reason: 'the clicked message is kept');
    expect(find.text('Crue (copie)'), findsOneWidget, reason: 'the copy is now open');

    await tap(tester, key('chat-menu'));
    await tap(tester, key('chat-duplicate'));
    expect(sessions.duplicated, ['s-active', 'copie']);
  });

  testWidgets('an error is shown; closing it keeps the conversation',
      (tester) async {
    final fake = await _bootChat(tester);
    await _type(tester, 'question');
    await tap(tester, _sendBtn);
    fake.current.add(ErrorEvent(message: 'Clé refusée'));
    await fake.current.close();
    await _settle(tester);
    expect(find.text('Clé refusée'), findsOneWidget);
    await tap(tester, key('chat-error-close'));
    expect(find.text('Clé refusée'), findsNothing);
    expect(find.text('question'), findsOneWidget, reason: 'the conversation stays');

    await turn(tester, fake, 'encore', 'Oui.');
    await tap(tester, key('chat-new'));
    expect(find.byIcon(Icons.auto_awesome), findsOneWidget);
  });

  testWidgets('drawer: tag, untag, archive and duplicate a discussion', (tester) async {
    final sessions = _FakeSessionsService(seeded: [_session('a', 'Alpha', tags: ['crue'])]);
    final fake = await _bootChat(tester, sessionsService: sessions);
    await _openDrawerViaHamburger(tester, fake);
    await tap(tester, key('session-menu-a'));
    await tap(tester, key('session-tag'));
    await tester.enterText(key('prompt-field'), 'urgent');
    await tap(tester, key('prompt-confirm'));
    expect(sessions.tagged, ['urgent']);
    await tap(tester, find.byTooltip('Retirer crue'));
    expect(sessions.untagged, ['crue']);
    await tap(tester, key('session-menu-a'));
    await tap(tester, key('session-archive'));
    expect(sessions.archived, ['a']);
    await tap(tester, key('session-menu-a'));
    await tap(tester, key('session-duplicate'));
    expect(sessions.duplicated, ['a']);
  });

  testWidgets('bot offline: no writing, and a button to start it', (tester) async {
    await _bootChat(tester, online: false);
    expect(find.text('Agent hors ligne'), findsOneWidget);
    expect(tester.widget<TextField>(_input).enabled, isFalse);
    await tap(tester, key('bot-start'));
    expect(find.text('Aucune base de données configurée.'), findsOneWidget);
  });

  // -------------------------------------------------------------------------
  // In the whole app, on the fixture DB: lore links, side panel, preview windows.
  // -------------------------------------------------------------------------

  /// Clicks a link of an answer (the same words also exist around the conversation).
  Future<void> followLink(WidgetTester tester, String text) async {
    await tester.tapOnText(
        find.textRange.ofSubstring(text, descendentOf: find.byType(ChatAnswer)));
    await _settle(tester, frames: 12);
  }

  final stored = [
    {'role': 'assistant', 'message_type': 'resume', 'content': 'Avant : la fondation.'},
    {'role': 'user', 'content': 'Qui est là ?'},
    {
      'role': 'assistant',
      'content': 'Ombrelin veille, comme au T1.',
      'tool_calls': [
        {'name': 'outilInconnu', 'input_summary': 'x', 'result_summary': 'Résultat bref'},
      ],
    },
  ];

  testWidgets('a stored discussion: summary, tool, gauge, links to the lore',
      (tester) async {
    await _bootApp(tester, _FakeSessionsService(
        seeded: [_session('s1', 'Veille', tags: ['garde'])], stored: stored, context: 12345));
    expect(find.text('Veille'), findsOneWidget);
    expect(find.text('garde'), findsOneWidget);
    expect(find.text('12,3k / 60k'), findsOneWidget);
    await tap(tester, find.text('Résumé de la discussion'));
    expect(find.text('Avant : la fondation.'), findsOneWidget);
    await tap(tester, find.text('outilInconnu'));
    expect(find.text('Résultat bref'), findsOneWidget);

    await followLink(tester, 'Ombrelin');
    expect(find.byType(EntityDetailScreen), findsOneWidget);
    // Two civilizations have played turn 1: the GM says which.
    await followLink(tester, 'T1');
    expect(find.text('Tour 1 : quelle civilisation ?'), findsOneWidget);
    await tap(tester, key('chat-turn-civ-1'));
    expect(tester.widget<TurnDetailScreen>(find.byType(TurnDetailScreen)).turnId, 1);
    expect(find.byType(ChatScreen), findsOneWidget, reason: 'the conversation stays');
    // A sheet's own arrow closes that sheet, not the conversation behind it.
    await tap(tester, key('turn-back'));
    expect(find.byType(TurnDetailScreen), findsNothing);
    expect(find.byType(EntityDetailScreen), findsOneWidget);
    expect(find.byType(ChatScreen), findsOneWidget);
    await tap(tester, find.byTooltip('Tout fermer'));
    expect(find.byType(EntityDetailScreen), findsNothing);
  });

  testWidgets('a draft survives leaving the conversation', (tester) async {
    await _bootApp(tester, _FakeSessionsService(seeded: [_session('s1', 'Veille')]));
    await tester.enterText(key('chat-input'), 'à moitié écrit');
    await tap(tester, key('shell-tab-timeline'));
    expect(find.byType(ChatScreen), findsNothing);
    await tap(tester, key('shell-tab-chat'));
    expect(tester.widget<TextField>(key('chat-input')).controller!.text, 'à moitié écrit');
  });

  // An overflow is a FlutterError, which fails the test by itself. Worst case: the
  // smallest window (main.dart), a lore sheet open beside a very long conversation.
  for (final theme in ['dark', 'light']) {
    testWidgets('no overflow in the smallest window ($theme)', (tester) async {
      const word = 'Hautesgrèvesdelabrumeinfiniequinefinitjamaisdesétendre';
      final sessions = _FakeSessionsService(
        seeded: [_session('s1', '$word $word', messages: 999, tags: ['$word$word', word])],
        context: 59999,
        stored: [
          {'role': 'assistant', 'message_type': 'compress', 'content': '$word $word'},
          {
            'role': 'user',
            'content': '[Aurelm a écrit :]\n> $word$word\n\n$word$word\n\n'
                '[Fichier: $word.md]\n$word $word$word',
          },
          {
            'role': 'assistant',
            'content': '# $word$word\n\n$word$word\n\n- $word\n\n> $word$word\n\n'
                '```\n$word$word$word\n```\n\n'
                '| $word | b | c |\n|---|---|---|\n| 1 | $word | 3 |\n\nVoir T2.',
            'tool_calls': [
              {'name': word, 'input_summary': '$word$word', 'result': '$word$word\n$word'},
            ],
          },
        ],
      );
      await _bootApp(tester, sessions,
          size: const Size(900, 600),
          theme: theme,
          offer: const ChatModels(
              models: ['$word$word', 'b'],
              defaultModel: '$word$word',
              efforts: ['xhigh'],
              defaultEffort: 'xhigh'));
      await followLink(tester, 'T2');
      expect(find.byType(TurnDetailScreen), findsOneWidget);
      await tap(tester, key('chat-tool-0'));
      await tap(tester, key('chat-msg-2-quote'));
      await tap(tester, key('chat-thinking-toggle'));
      await tap(tester, key('chat-drawer'));
      expect(key('drawer-session-s1'), findsOneWidget);
    });
  }
}
