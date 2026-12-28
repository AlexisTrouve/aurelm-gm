import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/grimoire_palette.dart';
import '../../data/database.dart';
import '../../models/map_background.dart';
import '../../providers/map_painting_provider.dart';
import '../grimoire/grimoire.dart';

/// Says that the map is being painted, waits for the bot, or could not be painted — then
/// with a button to try again. Nothing when there is nothing to say.
class MapPaintingStatus extends ConsumerWidget {
  const MapPaintingStatus({super.key, required this.map});

  final MapRow map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final background = ref.watch(mapBackgroundProvider(map));
    final message = background.message;
    if (message == null) return const SizedBox.shrink();
    return ParchmentPanel(
      style: ParchmentStyle.glass,
      framed: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        key: ValueKey('map-painting-${background.phase.name}'),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (background.phase == PaintingPhase.painting)
            const SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: GrimoireColors.gold),
            )
          else
            Icon(
              background.phase == PaintingPhase.failed
                  ? Icons.error_outline
                  : Icons.brush_outlined,
              size: 15,
              color: GrimoireColors.gold,
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: const TextStyle(color: GrimoireColors.inkLight, fontSize: 12.5),
            ),
          ),
          if (background.phase == PaintingPhase.failed) ...[
            const SizedBox(width: 8),
            TextButton(
              key: const ValueKey('map-painting-retry'),
              onPressed: () => ref.read(mapPaintingRepositoryProvider)?.request(map.id),
              child: const Text('Réessayer'),
            ),
          ],
        ],
      ),
    );
  }
}
