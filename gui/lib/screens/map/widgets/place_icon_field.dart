import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/database_provider.dart';
import '../../../providers/map_overlay_provider.dart';
import '../../home/world_map/map_medallion.dart';
import 'asset_picker_dialog.dart';

/// Image of one place in the map editor. Hidden while the cell names no place, as
/// the home map would have nothing to show it on.
class PlaceIconField extends ConsumerWidget {
  const PlaceIconField({super.key, required this.mapId, required this.q, required this.r});

  final int mapId;
  final int q;
  final int r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref
        .watch(mapPlacesProvider(mapId))
        .valueOrNull
        ?.where((p) => p.q == q && p.r == r)
        .firstOrNull;
    if (place == null) return const SizedBox.shrink();
    Future<void> save(int? assetId) async =>
        ref.read(databaseProvider)?.mapDao.setPlaceIcon(mapId, q, r, assetId);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          MapMedallion(name: place.kind.iconName, size: 34, own: place.icon),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('cell-place-icon'),
                onPressed: () async {
                  final asset = await AssetPickerDialog.show(context);
                  if (asset != null) await save(asset.id);
                },
                child: const Text('Mon image pour ce lieu'),
              ),
            ),
          ),
          if (place.icon != null)
            IconButton(
              key: const ValueKey('cell-place-icon-restore'),
              tooltip: 'Reprendre l’icône du type',
              icon: const Icon(Icons.undo, size: 18),
              onPressed: () => save(null),
            ),
        ],
      ),
    );
  }
}
