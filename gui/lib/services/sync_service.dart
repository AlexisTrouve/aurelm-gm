import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import '../core/constants/app_constants.dart';

/// What a health check found. [busy]: something listens but did not answer in time —
/// the bot stalls a few seconds on its first call to the agent.
enum BotProbe { up, busy, down }

class SyncService {
  final int port;
  final Duration healthTimeout;
  late final String _baseUrl;

  SyncService({
    this.port = AppConstants.botDefaultPort,
    this.healthTimeout = const Duration(seconds: 3),
  }) {
    _baseUrl = 'http://127.0.0.1:$port';
  }

  Future<bool> healthCheck() async => await probe() == BotProbe.up;

  Future<BotProbe> probe() async {
    // Connect first: a stalled bot still accepts connections, an absent one never does.
    // The HTTP timeout alone cannot tell them apart on Windows, which takes about 2 s
    // to refuse a closed local port.
    try {
      final socket =
          await Socket.connect(InternetAddress.loopbackIPv4, port, timeout: healthTimeout);
      socket.destroy();
    } on SocketException {
      return BotProbe.down;
    }
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl${AppConstants.botHealthEndpoint}'))
          .timeout(healthTimeout);
      if (response.statusCode == 200 && jsonDecode(response.body)['ok'] == true) {
        return BotProbe.up;
      }
      return BotProbe.down;
    } on TimeoutException {
      return BotProbe.busy;
    } catch (_) {
      return BotProbe.down;
    }
  }

  Future<Map<String, dynamic>> getStatus() async {
    final response = await http
        .get(Uri.parse('$_baseUrl${AppConstants.botStatusEndpoint}'))
        .timeout(const Duration(seconds: 5));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Status request failed: ${response.statusCode}');
  }

  /// Trigger a global sync. Returns immediately (202) — caller polls /progress.
  /// Also accepts 200 for backwards compatibility with older bot versions.
  Future<void> triggerSync() async {
    final response = await http
        .post(Uri.parse('$_baseUrl${AppConstants.botSyncEndpoint}'))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 202 || response.statusCode == 200) return;
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    throw Exception(data['error'] ?? 'Sync failed: ${response.statusCode}');
  }

  /// Check pending (unprocessed) messages for a specific Discord channel.
  /// Returns {new_messages, gm_posts, preview[]}.
  Future<Map<String, dynamic>?> channelPending(String channelId) async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/discord/channels/$channelId/pending'))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) return null;
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Per-civ count of unprocessed messages already stored in DB (no Discord fetch).
  /// Returns list of {civ_id, name, channel_id, pending_messages}.
  Future<List<Map<String, dynamic>>> fetchSyncPreview() async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/sync/preview'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return [];
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final civs = data['civs'] as List? ?? [];
      return civs.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  /// Sync a single channel: fetch Discord messages + run pipeline.
  /// Returns immediately (202) — caller polls /progress for completion.
  /// If [turnIndices] is provided, only imports those specific turns.
  Future<void> syncChannel(String channelId, {List<int>? turnIndices}) async {
    final query = turnIndices != null
        ? '?turns=${turnIndices.join(",")}'
        : '';
    final response = await http
        .post(Uri.parse('$_baseUrl/discord/channels/$channelId/sync$query'))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 202 || response.statusCode == 200) return;
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    throw Exception(data['error'] ?? 'Sync failed: ${response.statusCode}');
  }
}
