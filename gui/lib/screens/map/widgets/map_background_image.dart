import 'dart:io';

import 'package:flutter/material.dart';

import '../../../models/map_background.dart';

/// The map's background under the editor's grid, laid over the grid's canvas.
class MapBackgroundImage extends StatelessWidget {
  const MapBackgroundImage({super.key, required this.background, required this.size});

  final MapBackground background;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final path = background.path;
    if (path == null) return const SizedBox.shrink();
    return SizedBox.fromSize(
      size: size,
      child: Image.file(
        File(path),
        key: const ValueKey('map-editor-background'),
        fit: BoxFit.cover,
        // The old background stays until the new one is decoded.
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
  }
}
