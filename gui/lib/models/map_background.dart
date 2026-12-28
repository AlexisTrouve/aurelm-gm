import '../data/repositories/map_painting_repository.dart';

/// Where the painting of a map stands, as the GM should be told.
enum PaintingPhase {
  /// Nothing to say: up to date, the GM's own image, or no cells to paint.
  idle,
  painting,

  /// The bot, which paints, is not running.
  waiting,
  failed,
}

/// The background of a map: the GM's own image, else the one Aurelm painted.
class MapBackground {
  const MapBackground({this.path, this.painted = false, this.phase = PaintingPhase.idle});

  /// [ownImage] and [paintedImage] are absolute paths. [botRunning] counts a bot that is
  /// starting: its painting is about to begin.
  factory MapBackground.of({
    required String? ownImage,
    required String? paintedImage,
    required MapPainting? painting,
    required bool botRunning,
  }) {
    if (ownImage != null) return MapBackground(path: ownImage);
    return MapBackground(
      path: paintedImage,
      painted: paintedImage != null,
      phase: switch (painting) {
        null || (hasCells: false, imagePath: _, status: _) => PaintingPhase.idle,
        (hasCells: _, imagePath: _, status: 'failed') => PaintingPhase.failed,
        (hasCells: _, imagePath: _, status: 'ready') when paintedImage != null =>
          PaintingPhase.idle,
        _ => botRunning ? PaintingPhase.painting : PaintingPhase.waiting,
      },
    );
  }

  /// Absolute path, or null when there is no image (yet).
  final String? path;

  /// True when [path] was painted by Aurelm, false when the GM chose it.
  final bool painted;
  final PaintingPhase phase;

  /// What to tell the GM, null when there is nothing to say.
  String? get message => switch ((phase, path != null)) {
        (PaintingPhase.idle, _) => null,
        (PaintingPhase.painting, false) => 'Peinture de la carte en cours…',
        (PaintingPhase.painting, true) => 'Mise à jour du fond de carte…',
        (PaintingPhase.waiting, false) =>
          'La carte sera peinte dès que l\'assistant sera démarré.',
        (PaintingPhase.waiting, true) =>
          'Le fond de carte sera mis à jour dès que l\'assistant sera démarré.',
        (PaintingPhase.failed, false) => 'La carte n\'a pas pu être peinte.',
        (PaintingPhase.failed, true) =>
          'Le fond n\'a pas pu être mis à jour : l\'ancien reste affiché.',
      };
}
