import 'package:flutter/material.dart';

import '../../../models/map_overlay.dart';
import 'event_card.dart';
import 'hit_through.dart';
import 'map_placement.dart';
import 'map_view.dart';
import 'markers.dart';
import 'overlay_layout.dart';
import 'territory_painter.dart';

/// Everything drawn over the map image, following its zoom and pan.
///
/// WHY outside the zoomed child: markers must keep their size at every zoom, so
/// they are positioned from [transform] instead of being scaled by it.
class MapOverlay extends StatefulWidget {
  const MapOverlay({
    super.key,
    required this.placement,
    required this.view,
    required this.transform,
    required this.events,
    required this.places,
    required this.tokens,
    required this.territories,
    required this.pickedTurn,
    required this.openedEvents,
    required this.onOpenEvents,
    required this.onOpenEntity,
    required this.onOpenTurn,
  });

  final MapPlacement placement;
  final MapView view;
  final TransformationController transform;
  final List<MapEvent> events;
  final List<MapPlace> places;
  final List<MapToken> tokens;
  final List<TerritoryCell> territories;
  final int? pickedTurn;

  /// Ids of the events shown in the floating card; empty = no card.
  final Set<int> openedEvents;
  final ValueChanged<Set<int>> onOpenEvents;
  final ValueChanged<int> onOpenEntity;
  final ValueChanged<int> onOpenTurn;

  @override
  State<MapOverlay> createState() => _MapOverlayState();
}

class _MapOverlayState extends State<MapOverlay> {
  OverlayLayout? _layout;
  late List<TerritoryOutline> _outlines =
      territoryOutlines(widget.territories, widget.placement);

  @override
  void didUpdateWidget(MapOverlay old) {
    super.didUpdateWidget(old);
    _layout = null;
    // The frontiers of a wide empire are the costly part: only redo them on change.
    if (old.territories != widget.territories || old.placement != widget.placement) {
      _outlines = territoryOutlines(widget.territories, widget.placement);
    }
  }

  Offset _sceneOf(int q, int r) => widget.view.toScene(widget.placement.cellCenter(q, r));

  OverlayLayout _layoutAt(double zoom) {
    final current = _layout;
    if (current != null && current.zoom == zoom) return current;
    return _layout = OverlayLayout(
      zoom: zoom,
      sceneOf: _sceneOf,
      events: widget.events,
      places: widget.places,
      tokens: widget.tokens,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: CustomPaint(
            painter: TerritoryPainter(
              outlines: _outlines,
              view: widget.view,
              transform: widget.transform,
            ),
          ),
        ),
        ListenableBuilder(
          listenable: widget.transform,
          builder: (context, _) {
            final zoom = widget.transform.value.getMaxScaleOnAxis();
            final t = widget.transform.value.getTranslation();
            final pan = Offset(t.x, t.y);
            final card = _card(zoom, pan);
            return Stack(
              fit: StackFit.expand,
              children: [
                HitThrough(
                  child: Stack(fit: StackFit.expand, children: _markers(_layoutAt(zoom), pan)),
                ),
                if (card != null) card,
              ],
            );
          },
        ),
      ],
    );
  }

  List<Widget> _markers(OverlayLayout layout, Offset pan) {
    // Markers off screen are not built: a busy world has hundreds of them.
    final screen = (Offset.zero & widget.view.viewport).inflate(80);
    bool shown(Offset at) => screen.contains(at + pan);

    return [
      for (final p in layout.places)
        if (shown(p.at))
          Positioned(
            key: ValueKey('map-place-${p.place.q}-${p.place.r}'),
            left: p.at.dx + pan.dx - PlaceMarker.maxWidth / 2,
            width: PlaceMarker.maxWidth,
            // The medallion is centred on the cell, the name hangs below.
            top: p.at.dy + pan.dy - PlaceMarker.iconSize / 2,
            // Only the marker itself takes clicks, not the width reserved to centre it.
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: 1,
              child: PlaceMarker(
                place: p.place,
                named: p.named,
                onTap: switch (p.place.entityId) {
                  null => null,
                  final id => () => widget.onOpenEntity(id),
                },
              ),
            ),
          ),
      for (final g in layout.tokens)
        if (shown(g.at))
          for (final (i, token) in g.items.indexed)
            // Pawns stand on the cell's right, four per row, all clickable.
            Positioned(
              key: ValueKey('map-token-${token.entityId}'),
              left: g.at.dx + pan.dx + 32 + (i % 4) * (TokenMarker.size + 2),
              top: g.at.dy + pan.dy - 32 + (i ~/ 4) * (TokenMarker.size + 2),
              child: TokenMarker(token: token, onTap: () => widget.onOpenEntity(token.entityId)),
            ),
      for (final g in layout.events)
        if (shown(g.at))
          Positioned(
            key: ValueKey('map-event-${g.items.first.q}-${g.items.first.r}'),
            left: g.at.dx + pan.dx - EventMarker.size.width / 2,
            // Stands above the cell, clear of the place medallion and its name.
            top: g.at.dy + pan.dy - EventMarker.size.height - 17,
            child: EventMarker(
              events: g.items,
              pickedTurn: widget.pickedTurn,
              onTap: () => widget.onOpenEvents({for (final e in g.items) e.id}),
            ),
          ),
    ];
  }

  /// The card of the opened events, or null once none of them is visible any more
  /// (closed, or hidden by the ribbon).
  Widget? _card(double zoom, Offset pan) {
    final opened = [
      for (final e in widget.events)
        if (widget.openedEvents.contains(e.id)) e,
    ];
    if (opened.isEmpty) return null;
    final at = _sceneOf(opened.first.q, opened.first.r) * zoom + pan;
    return CustomSingleChildLayout(
      delegate: EventCardPosition(at - Offset(0, EventMarker.size.height / 2)),
      child: EventCard(
        key: const ValueKey('map-event-card'),
        events: opened,
        onClose: () => widget.onOpenEvents(const {}),
        onOpenTurn: widget.onOpenTurn,
      ),
    );
  }
}
