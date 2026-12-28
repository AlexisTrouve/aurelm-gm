import '../models/map_overlay.dart';

/// The events known at turn [turn], the most relevant first.
///
/// WHAT: null = the present, everything shows. Otherwise the events up to that turn
/// NUMBER: turn ids are per civ and say nothing about chronology. An undated event
/// cannot be placed before or after a past turn, so it only shows in the present.
/// HOW: latest turn first (so the picked turn leads), undated last; events sharing a
/// marker take its icon and turn tag from the first one.
List<MapEvent> eventsAsOf(List<MapEvent> events, int? turn) {
  final known = [
    for (final e in events)
      if (turn == null || (e.turnNumber != null && e.turnNumber! <= turn)) e,
  ];
  return known
    ..sort((a, b) {
      final byTurn = (b.turnNumber ?? -1).compareTo(a.turnNumber ?? -1);
      return byTurn != 0 ? byTurn : b.id.compareTo(a.id);
    });
}
