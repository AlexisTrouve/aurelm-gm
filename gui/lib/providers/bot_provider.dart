import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../services/bot_service.dart';
import '../services/sync_service.dart';
import 'database_provider.dart';
import 'enrollment_provider.dart';

final botServiceProvider = Provider<BotService>((ref) {
  final service = BotService();
  ref.onDispose(() => service.dispose());
  return service;
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(port: AppConstants.botDefaultPort);
});

/// True while a start is under way, whoever asked for it (app launch or button). The
/// first start after an install took 20 s: without this the app looked broken.
final botStartingProvider = StateProvider<bool>((ref) => false);

/// Starts the bot on a database, with the secrets it needs. Every start goes through
/// here: one that forgets them gives an agent that runs but cannot answer.
///
/// Secrets come from the OS-sealed store and are handed over through the environment —
/// they never land in a file the bot reads. Without an LLM service the agent is disabled
/// (/chat → 503 with a message saying what to set); the Discord token is null when the user skipped that step
/// (bot runs HTTP-only, no gateway).
///
/// No interpreter named here: BotService picks the packaged Python, or the dev one.
/// Naming 'py -3.12' guaranteed failure on a machine without Python.
final startBotProvider = Provider<Future<bool> Function(String dbPath)>((ref) {
  return (dbPath) async {
    final keyStore = ref.read(keyStoreProvider);
    final starting = ref.read(botStartingProvider.notifier);
    starting.state = true;
    try {
      final ok = await ref.read(botServiceProvider).start(
            dbPath: dbPath,
            llm: await ref.read(llmServiceProvider.future),
            discordToken: await keyStore.readDiscordToken(),
            openRouterKey: await keyStore.readOpenRouterKey(),
          );
      if (ok) {
        // Check now, so "online" follows "starting" without an "offline" in between.
        ref.invalidate(botHealthProvider);
        await ref.read(botHealthProvider.future);
      }
      return ok;
    } finally {
      starting.state = false;
    }
  };
});

/// Auto-starts the bot on app launch if it's not already running.
///
/// Watch this provider from the root widget so it activates at startup.
/// Uses the configured DB path — no-op if no DB is selected yet.
/// Silent: failures are swallowed (bot may not be installed or path wrong).
final autoStartBotProvider = FutureProvider<void>((ref) async {
  final dbPath = ref.watch(dbPathProvider);
  if (dbPath == null) return; // No DB configured yet

  // Check if already running before spawning a process
  if (await ref.read(syncServiceProvider).probe() != BotProbe.down) return;
  await ref.read(startBotProvider)(dbPath);
});

/// Whether the bot HTTP server is reachable: checked at once, then every 5 s. A busy
/// bot keeps its last known state, so a slow answer never shows it as offline.
final botHealthProvider = StreamProvider<bool>((ref) {
  final syncService = ref.watch(syncServiceProvider);
  var online = false;
  Future<bool> check() async {
    final probe = await syncService.probe();
    if (probe != BotProbe.busy) online = probe == BotProbe.up;
    return online;
  }

  Stream<bool> watch() async* {
    yield await check();
    yield* Stream.periodic(const Duration(seconds: 5)).asyncMap((_) => check());
  }

  return watch();
});

// Sync state
enum SyncStatus { idle, syncing, success, error }

class SyncState {
  final SyncStatus status;
  final Map<String, dynamic>? result;
  final String? error;

  const SyncState({
    this.status = SyncStatus.idle,
    this.result,
    this.error,
  });

  SyncState copyWith({
    SyncStatus? status,
    Map<String, dynamic>? result,
    String? error,
  }) {
    return SyncState(
      status: status ?? this.status,
      result: result ?? this.result,
      error: error ?? this.error,
    );
  }
}

final syncStateProvider =
    StateNotifierProvider<SyncStateNotifier, SyncState>((ref) {
  final syncService = ref.watch(syncServiceProvider);
  return SyncStateNotifier(syncService);
});

class SyncStateNotifier extends StateNotifier<SyncState> {
  final SyncService _syncService;

  SyncStateNotifier(this._syncService) : super(const SyncState());

  Future<void> triggerSync() async {
    if (state.status == SyncStatus.syncing) return;
    state = state.copyWith(status: SyncStatus.syncing, error: null);
    try {
      await _syncService.triggerSync(); // returns 202 immediately
      state = state.copyWith(status: SyncStatus.success, result: {});
    } catch (e) {
      state = state.copyWith(status: SyncStatus.error, error: e.toString());
    }
  }
}
