import 'dart:io';

import 'package:aurelm_gui/services/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A bot busy for a few seconds is not a dead bot: the app used to say "Hors ligne"
/// and offer to start a second one.
void main() {
  test('tells a bot that answers, one that is busy, and none at all', () async {
    var delay = Duration.zero;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      await Future<void>.delayed(delay);
      request.response.write('{"ok": true}');
      await request.response.close();
    });
    final service = SyncService(
        port: server.port, healthTimeout: const Duration(milliseconds: 300));

    expect(await service.probe(), BotProbe.up);

    delay = const Duration(seconds: 1);
    expect(await service.probe(), BotProbe.busy);

    await server.close(force: true);
    expect(await service.probe(), BotProbe.down);
  });
}
