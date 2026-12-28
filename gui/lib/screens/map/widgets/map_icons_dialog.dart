import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/place_kind.dart';
import '../../../providers/map_icon_provider.dart';
import '../../home/world_map/event_kind.dart';
import '../../home/world_map/map_medallion.dart';
import 'asset_picker_dialog.dart';

/// "Icônes de la carte": the GM swaps any built-in icon for an image of their own.
class MapIconsDialog extends ConsumerWidget {
  const MapIconsDialog({super.key});

  static Future<void> show(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => const MapIconsDialog());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final replaced = ref.watch(customMapIconsProvider).valueOrNull?.keys.toSet() ?? const {};
    Widget section(String title, Iterable<(String, String)> icons) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (icon, label) in icons)
                  _IconTile(icon: icon, label: label, replaced: replaced.contains(icon)),
              ],
            ),
          ],
        );

    return AlertDialog(
      title: const Text('Icônes de la carte'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Clique une icône pour la remplacer par ton image, partout sur la carte.'),
              const SizedBox(height: 16),
              section('Événements', EventKind.values.map((k) => (k.name, k.label))),
              const SizedBox(height: 16),
              section('Lieux', PlaceKind.values.map((k) => (k.iconName, k.label))),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('map-icons-close'),
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}

class _IconTile extends ConsumerWidget {
  const _IconTile({required this.icon, required this.label, required this.replaced});

  final String icon;
  final String label;
  final bool replaced;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
        width: 116,
        height: 116,
        child: Column(
          children: [
            InkWell(
              key: ValueKey('map-icon-$icon'),
              onTap: () async {
                final asset = await AssetPickerDialog.show(context);
                if (asset == null) return;
                await ref.read(mapIconRepositoryProvider)?.replace(icon, asset.id);
              },
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(children: [
                  MapMedallion(name: icon, size: 48),
                  const SizedBox(height: 6),
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ),
            if (replaced)
              InkWell(
                key: ValueKey('map-icon-restore-$icon'),
                onTap: () => ref.read(mapIconRepositoryProvider)?.restore(icon),
                child: Text('Rétablir',
                    style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12)),
              ),
          ],
        ),
      );
}
