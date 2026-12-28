import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// An image imported by the GM to stand in for a built-in map icon.
class CustomIcon {
  const CustomIcon({required this.bytes, required this.cutOut});

  factory CustomIcon.decode(Uint8List bytes) =>
      CustomIcon(bytes: bytes, cutOut: _hasTransparentCorner(bytes));

  final Uint8List bytes;

  /// The image brings its own shape: it is drawn as is. A full rectangle (a photo, a
  /// scan) is instead set in a round gold frame, like the built-in medallions.
  final bool cutOut;

  static bool _hasTransparentCorner(Uint8List bytes) {
    final image = img.decodeImage(bytes);
    if (image == null || !image.hasAlpha) return false;
    final right = image.width - 1;
    final bottom = image.height - 1;
    return [(0, 0), (right, 0), (0, bottom), (right, bottom)]
        .any((c) => image.getPixel(c.$1, c.$2).aNormalized < 0.5);
  }
}
