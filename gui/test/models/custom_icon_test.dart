import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:aurelm_gui/models/custom_icon.dart';

void main() {
  Uint8List png({required int channels, int cornerAlpha = 255}) {
    final image = img.Image(width: 8, height: 8, numChannels: channels);
    img.fill(image, color: img.ColorRgba8(90, 60, 30, 255));
    if (channels == 4) image.setPixelRgba(0, 0, 90, 60, 30, cornerAlpha);
    return Uint8List.fromList(img.encodePng(image));
  }

  test('an image with a transparent corner keeps its own shape', () {
    expect(CustomIcon.decode(png(channels: 4, cornerAlpha: 0)).cutOut, isTrue);
  });

  test('a full rectangle gets the round frame, even with an unused alpha channel', () {
    expect(CustomIcon.decode(png(channels: 3)).cutOut, isFalse);
    expect(CustomIcon.decode(png(channels: 4)).cutOut, isFalse);
  });
}
