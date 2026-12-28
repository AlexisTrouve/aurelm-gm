import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database.dart';
import '../../../providers/map_painting_provider.dart';

/// Toolbar: whose background this is. On an image chosen by the GM, a button brings back
/// the one Aurelm paints.
class BackgroundOrigin extends ConsumerWidget {
  const BackgroundOrigin({super.key, required this.map});

  final MapRow map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final background = ref.watch(mapBackgroundProvider(map));
    if (background.painted) {
      return const Tooltip(
        message: 'Fond peint par Aurelm à partir des cases. Il suit leurs changements.',
        child: Padding(
          key: ValueKey('map-background-painted'),
          padding: EdgeInsets.all(8),
          child: Icon(Icons.brush_outlined, size: 18),
        ),
      );
    }
    if (background.path == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('map-use-painted'),
      icon: const Icon(Icons.format_paint_outlined, size: 18),
      tooltip: 'Remplacer mon image par le fond peint par Aurelm',
      onPressed: () => ref.read(mapPaintingRepositoryProvider)?.removeOwnImage(map.id),
    );
  }
}
