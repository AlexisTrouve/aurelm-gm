import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/map_overlay_repository.dart';
import '../models/map_overlay.dart';
import '../utils/events_as_of.dart';
import 'current_turn_provider.dart';
import 'database_provider.dart';

final _repositoryProvider = Provider<MapOverlayRepository?>((ref) {
  final db = ref.watch(databaseProvider);
  return db == null ? null : MapOverlayRepository(db);
});

/// All events of a map, whatever the picked turn.
final mapEventsProvider = StreamProvider.family<List<MapEvent>, int>((ref, mapId) =>
    ref.watch(_repositoryProvider)?.watchEvents(mapId) ?? const Stream.empty());

/// The events to show for the turn picked on the ribbon.
final visibleMapEventsProvider = Provider.family<AsyncValue<List<MapEvent>>, int>((ref, mapId) {
  final turn = ref.watch(currentTurnProvider);
  return ref.watch(mapEventsProvider(mapId)).whenData((e) => eventsAsOf(e, turn));
});

// Places, tokens and territories have no history in the base: they always show
// their current state (the map says so when a past turn is picked).

final mapPlacesProvider = StreamProvider.family<List<MapPlace>, int>((ref, mapId) =>
    ref.watch(_repositoryProvider)?.watchPlaces(mapId) ?? const Stream.empty());

final mapTokensProvider = StreamProvider.family<List<MapToken>, int>((ref, mapId) =>
    ref.watch(_repositoryProvider)?.watchTokens(mapId) ?? const Stream.empty());

final mapTerritoriesProvider = StreamProvider.family<List<TerritoryCell>, int>((ref, mapId) =>
    ref.watch(_repositoryProvider)?.watchTerritories(mapId) ?? const Stream.empty());
