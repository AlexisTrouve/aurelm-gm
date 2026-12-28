import 'package:flutter/material.dart';

/// Builds with the pixel size of [image] once it is known.
///
/// WHY: placing a cell needs the image's proportions, which `Image` never exposes.
/// The decode is shared with the `Image` widget through Flutter's image cache.
class ImageSizeBuilder extends StatefulWidget {
  const ImageSizeBuilder({super.key, required this.image, required this.builder});

  final ImageProvider image;

  /// [size] is null while loading; [failed] = missing or unreadable image.
  final Widget Function(BuildContext context, Size? size, bool failed) builder;

  @override
  State<ImageSizeBuilder> createState() => _ImageSizeBuilderState();
}

class _ImageSizeBuilderState extends State<ImageSizeBuilder> {
  late final _listener = ImageStreamListener(
    (info, _) {
      final size = Size(info.image.width.toDouble(), info.image.height.toDouble());
      info.dispose();
      setState(() {
        _size = size;
        _failed = false;
      });
    },
    onError: (_, __) => setState(() => _failed = true),
  );
  ImageStream? _stream;
  Size? _size;
  bool _failed = false;

  void _resolve() {
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(ImageSizeBuilder old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) _resolve();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _size, _failed);
}
