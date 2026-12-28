// What the turn ribbon does to the events of the home map.
import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/models/map_overlay.dart';
import 'package:aurelm_gui/utils/events_as_of.dart';

MapEvent _event(int id, {int? turnId, int? number}) => MapEvent(
    id: id, q: 0, r: 0, type: 'note', description: 'e$id', turnId: turnId, turnNumber: number);

void main() {
  // Two civs: turn id 9 is the second civ's FIRST turn.
  final events = [
    _event(1, turnId: 1, number: 1),
    _event(2, turnId: 2, number: 2),
    _event(3, turnId: 9, number: 1),
    _event(4),
    _event(5, turnId: 3, number: 3),
  ];
  List<int> ids(int? turn) => [for (final e in eventsAsOf(events, turn)) e.id];

  test('the present shows everything, latest turn first, undated last', () {
    expect(ids(null), [5, 2, 3, 1, 4]);
  });

  test('a past turn shows the events up to its NUMBER, whatever the turn id', () {
    expect(ids(1), [3, 1]);
    expect(ids(2), [2, 3, 1]);
  });

  test('an undated event never shows on a past turn', () {
    expect(ids(99), isNot(contains(4)));
  });

  test('the source list is left untouched', () {
    eventsAsOf(events, null);
    expect(events.first.id, 1);
  });
}
