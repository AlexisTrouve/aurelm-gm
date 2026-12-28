import 'package:flutter/material.dart';

import 'map_medallion.dart';

/// How an event type (`map_cell_events.event_type`) reads on the map.
enum EventKind {
  settlement('Fondation'),
  battle('Bataille'),
  discovery('Découverte'),
  diplomatic('Diplomatie'),
  migration('Migration'),
  disaster('Catastrophe'),
  note('Note');

  const EventKind(this.label);

  final String label;

  /// An unknown type reads as a plain note rather than vanishing from the map.
  static EventKind of(String type) => values.asNameMap()[type] ?? note;
}

/// The icon of an event type.
class EventGlyph extends StatelessWidget {
  const EventGlyph({super.key, required this.kind, required this.size});

  final EventKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => MapMedallion(name: kind.name, size: size);
}
