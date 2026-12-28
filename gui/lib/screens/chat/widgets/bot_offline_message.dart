import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/bot_provider.dart';
import '../../../providers/database_provider.dart';
import 'chat_sheet.dart';

/// Said wherever the discussions are unreachable because the bot is not running,
/// with the button that starts it. E2E key: `bot-start`.
class BotOfflineMessage extends ConsumerStatefulWidget {
  const BotOfflineMessage({super.key});

  @override
  ConsumerState<BotOfflineMessage> createState() => _BotOfflineMessageState();
}

class _BotOfflineMessageState extends ConsumerState<BotOfflineMessage> {
  String? _error;

  Future<void> _start() async {
    final dbPath = ref.read(dbPathProvider);
    if (dbPath == null) {
      setState(() => _error = 'Aucune base de données configurée.');
      return;
    }
    setState(() => _error = null);
    final ok = await ref.read(startBotProvider)(dbPath);
    if (!mounted) return;
    if (!ok) {
      setState(() => _error =
          "Échec du démarrage. Relancez Aurelm ; si cela persiste, réinstallez l'application.");
    }
  }

  @override
  Widget build(BuildContext context) => ref.watch(botStartingProvider)
      ? const SheetMessage(
          icon: Icons.hourglass_top,
          title: 'Démarrage en cours…',
          text: "L'agent se prépare. La première fois après une installation, "
              'cela peut prendre une vingtaine de secondes.',
          action: CircularProgressIndicator(),
        )
      : SheetMessage(
        icon: Icons.cloud_off,
        title: 'Agent hors ligne',
        text: "Le bot n'est pas joignable (port 8473).\n"
            'Démarrez-le pour retrouver vos discussions.',
        action: Column(
          children: [
            FilledButton.icon(
              key: const ValueKey('bot-start'),
              onPressed: _start,
              icon: const Icon(Icons.play_arrow),
              label: const Text("Démarrer l'agent"),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      );
}
