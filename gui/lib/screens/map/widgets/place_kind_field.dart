import 'package:flutter/material.dart';

import '../../../models/place_kind.dart';
import '../../home/world_map/map_medallion.dart';

/// "Type de lieu" in the map editor: automatic (read from the name) or picked.
class PlaceKindField extends StatelessWidget {
  const PlaceKindField({
    super.key,
    required this.placeName,
    required this.picked,
    required this.onChanged,
  });

  /// Name used by the automatic choice; null when the cell has none yet.
  final String? placeName;

  /// Null = automatic.
  final PlaceKind? picked;
  final ValueChanged<PlaceKind?> onChanged;

  @override
  Widget build(BuildContext context) {
    final guess = PlaceKind.fromName(placeName ?? '');
    return DropdownButtonFormField<PlaceKind?>(
      value: picked,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Type de lieu',
        border: OutlineInputBorder(),
      ),
      items: [
        _item(null, guess, 'Automatique (${guess.label})'),
        for (final k in PlaceKind.values) _item(k, k, k.label),
      ],
      onChanged: onChanged,
    );
  }

  DropdownMenuItem<PlaceKind?> _item(PlaceKind? value, PlaceKind icon, String text) =>
      DropdownMenuItem(
        value: value,
        child: Row(children: [
          MapMedallion(name: icon.iconName, size: 24),
          const SizedBox(width: 10),
          Expanded(child: Text(text, overflow: TextOverflow.ellipsis)),
        ]),
      );
}
