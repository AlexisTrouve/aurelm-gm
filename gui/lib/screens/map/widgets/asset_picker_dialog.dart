import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database.dart';
import '../../../providers/map_provider.dart';
import '../asset_importer.dart';

/// Picks an image: from the library, or a file imported on the spot.
class AssetPickerDialog extends ConsumerWidget {
  const AssetPickerDialog({super.key});

  static Future<MapAssetRow?> show(BuildContext context) =>
      showDialog<MapAssetRow>(context: context, builder: (_) => const AssetPickerDialog());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assets = ref.watch(allAssetsProvider);
    return AlertDialog(
      title: const Text('Choisir une image'),
      content: SizedBox(
        width: 420,
        height: 260,
        child: assets.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Bibliothèque illisible : $e'),
          data: (list) => list.isEmpty
              ? const Center(child: Text('La bibliothèque est vide : importe un fichier.'))
              : GridView.extent(
                  maxCrossAxisExtent: 92,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [for (final a in list) _tile(context, a)],
                ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton.icon(
          key: const ValueKey('asset-picker-import'),
          icon: const Icon(Icons.upload_file, size: 18),
          label: const Text('Importer un fichier'),
          onPressed: () async {
            final asset = await showAssetImportDialog(context, ref);
            if (asset != null && context.mounted) Navigator.pop(context, asset);
          },
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, MapAssetRow asset) => Tooltip(
        message: asset.name,
        child: InkWell(
          key: ValueKey('asset-picker-${asset.id}'),
          onTap: () => Navigator.pop(context, asset),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Image.memory(asset.data, fit: BoxFit.contain, gaplessPlayback: true),
          ),
        ),
      );
}
