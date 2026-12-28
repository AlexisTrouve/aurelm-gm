import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/grimoire_palette.dart';
import '../../../data/database.dart';
import '../../../models/map_background.dart';
import '../../../providers/current_turn_provider.dart';
import '../../../providers/map_icon_provider.dart';
import '../../../providers/map_overlay_provider.dart';
import '../../../widgets/common/map_painting_status.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'image_size_builder.dart';
import 'map_notice.dart';
import 'map_overlay.dart';
import 'map_placement.dart';
import 'map_view.dart';

/// The world map of the home: the image, full-bleed, with the game on top.
///
/// WHAT: pan and zoom, territories, places, pawns and events; it follows the turn
/// picked on the ribbon and opens sheets in the shell's right panel.
/// HOW: a map without a readable image still shows its markers, laid out on the
/// grid's own proportions — the events matter more than their backdrop.
class WorldMapLayer extends StatelessWidget {
  /// Keyed by map: another map starts from its own full view.
  WorldMapLayer({required this.map, required this.background}) : super(key: ValueKey(map.id));

  final MapRow map;
  final MapBackground background;

  @override
  Widget build(BuildContext context) {
    final path = background.path;
    if (path == null) {
      // While it is being painted, the status says so instead.
      return _surface(
          null, null, background.message == null ? 'Cette carte n\'a pas d\'image.' : '');
    }
    final image = FileImage(File(path));
    return ImageSizeBuilder(
      image: image,
      builder: (context, size, failed) => failed
          ? _surface(null, null, 'Image de carte introuvable :\n$path')
          : _surface(image, size, null),
    );
  }

  Widget _surface(ImageProvider? image, Size? imageSize, String? problem) => LayoutBuilder(
        builder: (context, c) => _MapSurface(
          map: map,
          image: image,
          imageSize: imageSize,
          problem: problem,
          viewport: c.biggest,
        ),
      );
}

class _MapSurface extends ConsumerStatefulWidget {
  const _MapSurface({
    required this.map,
    required this.image,
    required this.imageSize,
    required this.problem,
    required this.viewport,
  });

  final MapRow map;
  final ImageProvider? image;

  /// Null while the image loads: markers wait for it rather than jump.
  final Size? imageSize;

  /// Why there is no image, shown in its place.
  final String? problem;
  final Size viewport;

  @override
  ConsumerState<_MapSurface> createState() => _MapSurfaceState();
}

class _MapSurfaceState extends ConsumerState<_MapSurface> {
  final _transform = TransformationController();
  late MapPlacement? _placement = _placementOf(widget);
  Set<int> _openedEvents = const {};

  static MapPlacement? _placementOf(_MapSurface w) {
    if (w.image != null && w.imageSize == null) return null;
    MapPlacement on(Size image) => MapPlacement(
          gridType: w.map.gridType,
          cols: w.map.gridCols,
          rows: w.map.gridRows,
          imageSize: image,
        );
    // No image: the grid's canvas stands in for it.
    return on(w.imageSize ?? on(const Size.square(1)).grid.canvasSize);
  }

  MapView? _viewOf(_MapSurface w, MapPlacement? placement) => placement == null
      ? null
      : MapView(viewport: w.viewport, imageSize: placement.imageSize);

  @override
  void didUpdateWidget(_MapSurface old) {
    super.didUpdateWidget(old);
    final before = _viewOf(old, _placement);
    if (old.imageSize != widget.imageSize || old.map != widget.map || old.image != widget.image) {
      _placement = _placementOf(widget);
    }
    if (old.viewport != widget.viewport && before != null) {
      // After the frame: the viewer listens to the transform and cannot be marked
      // dirty while it is being built.
      final after = _viewOf(widget, _placement);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && after != null) _transform.value = after.carryOver(_transform.value, before);
      });
    }
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  /// Opens a sheet over the map. When one is already open it is replaced, so
  /// "back" returns to the map instead of replaying every marker clicked.
  void _openSheet(String location) =>
      context.canPop() ? context.pushReplacement(location) : context.push(location);

  void _showEvents(Set<int> ids) => setState(() => _openedEvents = ids);

  @override
  Widget build(BuildContext context) {
    final mapId = widget.map.id;
    final turn = ref.watch(currentTurnProvider);
    final events = ref.watch(visibleMapEventsProvider(mapId));
    final places = ref.watch(mapPlacesProvider(mapId));
    final tokens = ref.watch(mapTokensProvider(mapId));
    final territories = ref.watch(mapTerritoriesProvider(mapId));

    final placement = _placement;
    final view = _viewOf(widget, placement);
    final failed = [events, places, tokens, territories, ref.watch(customMapIconsProvider)]
        .any((v) => v.hasError);
    final timeless =
        [places, tokens, territories].any((v) => v.valueOrNull?.isNotEmpty ?? false);

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: () => _showEvents(const {}),
          child: InteractiveViewer(
            transformationController: _transform,
            minScale: 1,
            maxScale: 6,
            boundaryMargin: view?.overflow ?? EdgeInsets.zero,
            child: _backdrop(view),
          ),
        ),
        if (placement != null && view != null)
          MapOverlay(
            placement: placement,
            view: view,
            transform: _transform,
            events: events.valueOrNull ?? const [],
            places: places.valueOrNull ?? const [],
            tokens: tokens.valueOrNull ?? const [],
            territories: territories.valueOrNull ?? const [],
            pickedTurn: turn,
            openedEvents: _openedEvents,
            onOpenEvents: _showEvents,
            onOpenEntity: (id) => _openSheet('/entities/$id'),
            onOpenTurn: (id) => _openSheet('/turns/$id'),
          ),
        Positioned(
          left: 16,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MapPaintingStatus(map: widget.map),
              if (failed)
                const MapNotice(
                  key: ValueKey('map-overlay-error'),
                  icon: Icons.error_outline,
                  text: 'Lecture des événements, des lieux ou des icônes impossible.',
                ),
              if (turn != null && timeless)
                MapNotice(
                  key: const ValueKey('map-timeless-notice'),
                  icon: Icons.hourglass_bottom,
                  text: 'Lieux, pions et territoires : état actuel, pas celui de T$turn.',
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _backdrop(MapView? view) {
    final image = widget.image;
    if (image == null) {
      return GrimoireBackground(
        child: Center(
          child: Text(
            widget.problem!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
      );
    }
    final world = view?.worldSize ?? widget.viewport;
    return ColoredBox(
      color: GrimoireColors.abyss,
      // The image is larger than the viewport on one axis; panning reveals the rest.
      child: OverflowBox(
        minWidth: world.width,
        maxWidth: world.width,
        minHeight: world.height,
        maxHeight: world.height,
        child: Image(
          key: const ValueKey('map-layer-image'),
          image: image,
          fit: BoxFit.cover,
          // The old background stays until the repainted one is decoded.
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
