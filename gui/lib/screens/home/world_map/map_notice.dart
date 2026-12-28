import 'package:flutter/material.dart';

import '../../../core/theme/grimoire_palette.dart';
import '../../../widgets/grimoire/grimoire.dart';

/// A discreet line at the bottom of the map: what the GM sees is not quite what
/// the ribbon says, or something could not be read.
class MapNotice extends StatelessWidget {
  const MapNotice({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: ParchmentPanel(
            style: ParchmentStyle.glass,
            framed: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: GrimoireColors.gold),
                const SizedBox(width: 8),
                Text(
                  text,
                  style: const TextStyle(color: GrimoireColors.inkLight, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
      );
}
