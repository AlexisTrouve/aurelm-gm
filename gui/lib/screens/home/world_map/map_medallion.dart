import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/grimoire_palette.dart';
import '../../../models/custom_icon.dart';
import '../../../providers/map_icon_provider.dart';

/// A map icon: the GM's own image when there is one, else the painted medallion.
class MapMedallion extends ConsumerWidget {
  const MapMedallion({super.key, required this.name, required this.size, this.own});

  /// File name in `assets/map_icons/`, without extension.
  final String name;
  final double size;

  /// Image of this very marker; it wins over the one replacing its whole kind.
  final CustomIcon? own;

  static const _shadow = [
    BoxShadow(color: Colors.black54, blurRadius: 2, spreadRadius: 1),
    BoxShadow(color: Colors.black87, blurRadius: 7, offset: Offset(0, 3)),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final custom = own ?? ref.watch(customMapIconsProvider).valueOrNull?[name];
    if (custom != null && custom.cutOut) return _image(MemoryImage(custom.bytes), BoxFit.contain);
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: _shadow),
      foregroundDecoration: custom == null
          ? null
          : BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: GrimoireColors.gold, width: size / 16),
            ),
      child: custom == null
          ? _image(AssetImage('assets/map_icons/$name.png'), BoxFit.contain)
          : ClipOval(child: _image(MemoryImage(custom.bytes), BoxFit.cover)),
    );
  }

  Widget _image(ImageProvider image, BoxFit fit) => Image(
        image: image,
        width: size,
        height: size,
        fit: fit,
        gaplessPlayback: true,
        // The source is several times larger than its display size: medium uses
        // mipmaps, the other qualities would make the engraving shimmer.
        filterQuality: FilterQuality.medium,
      );
}
