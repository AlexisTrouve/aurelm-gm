import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/map_overlay.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'event_kind.dart';

/// Floating card with the text of the clicked events.
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.events,
    required this.onClose,
    required this.onOpenTurn,
  });

  final List<MapEvent> events;
  final VoidCallback onClose;
  final ValueChanged<int> onOpenTurn;

  static const double width = 310;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      // Swallows clicks: tapping the card's paper must not count as tapping the map.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: Material(
          type: MaterialType.transparency,
          child: ParchmentPanel(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        events.length == 1 ? 'Événement' : '${events.length} événements',
                        style: TextStyle(
                          fontFamily: GrimoireFonts.serif,
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          fontFeatures: GrimoireFonts.liningFigures,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('map-event-card-close'),
                      tooltip: 'Fermer',
                      iconSize: 18,
                      visualDensity: VisualDensity.compact,
                      onPressed: onClose,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final e in events) _EventEntry(event: e, onOpenTurn: onOpenTurn),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EventEntry extends StatelessWidget {
  const _EventEntry({required this.event, required this.onOpenTurn});

  final MapEvent event;
  final ValueChanged<int> onOpenTurn;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final kind = EventKind.of(event.type);
    final turnId = event.turnId;
    return Padding(
      key: ValueKey('map-event-item-${event.id}'),
      padding: const EdgeInsets.fromLTRB(0, 6, 6, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EventGlyph(kind: kind, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kind.label, style: TextStyle(color: muted, fontSize: 12)),
                const SizedBox(height: 2),
                Text(event.description),
                const SizedBox(height: 6),
                if (turnId == null)
                  Text('Sans tour rattaché',
                      style: TextStyle(color: muted, fontSize: 12, fontStyle: FontStyle.italic))
                else
                  Tooltip(
                    message: 'Ouvrir le tour',
                    child: TurnChip(
                      key: ValueKey('map-event-open-turn-${event.id}'),
                      turnNumber: event.turnNumber!,
                      label: event.civName,
                      onTap: () => onOpenTurn(turnId),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Puts the card beside its marker, always whole inside the map.
///
/// The card opens on the marker's left when the marker is past the first 40 %:
/// the right third of the map is where the sheets dock.
class EventCardPosition extends SingleChildLayoutDelegate {
  const EventCardPosition(this.anchor);

  /// The marker's position on screen.
  final Offset anchor;

  static const double _gap = 42;
  static const double _margin = 12;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(const EdgeInsets.all(_margin));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = anchor.dx > size.width * 0.4 ? anchor.dx - _gap - childSize.width : anchor.dx + _gap;
    double inside(double v, double room, double extent) =>
        v.clamp(_margin, (room - extent - _margin).clamp(_margin, double.infinity));
    return Offset(
      inside(left, size.width, childSize.width),
      inside(anchor.dy - childSize.height / 2, size.height, childSize.height),
    );
  }

  @override
  bool shouldRelayout(EventCardPosition old) => old.anchor != anchor;
}
