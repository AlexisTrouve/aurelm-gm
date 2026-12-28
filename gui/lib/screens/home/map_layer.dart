import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../models/map_background.dart';
import '../../providers/map_painting_provider.dart';
import '../../providers/map_provider.dart';
import 'world_map/world_map_layer.dart';

// ---------------------------------------------------------------------------
// The map-layer SLOT — the contract between the shell and the map renderer.
// ---------------------------------------------------------------------------
//
// WHAT: the centre of the shell shows "the world map". Which map, and the decision
// "map vs. map-less home", belong to the shell ([MapStage]); HOW the map is drawn
// belongs to a renderer plugged in through [mapLayerBuilderProvider].
// WHY a provider-held builder: the renderer can be replaced (or stubbed) by
// overriding ONE provider, without editing the shell, the router or any screen.
// The renderer reads `currentTurnProvider` itself to follow the ribbon.

/// What the shell hands to the map renderer.
@immutable
class MapLayerData {
  const MapLayerData({required this.map, required this.background});

  /// The map row to draw (cells/events/pawns are fetched by id through the
  /// existing map providers).
  final MapRow map;

  /// The image under the markers — the GM's own, or painted by Aurelm.
  final MapBackground background;
}

/// Builds the centre map layer for [data]. Must fill its constraints.
typedef MapLayerBuilder = Widget Function(BuildContext context, MapLayerData data);

/// The active map renderer.
final mapLayerBuilderProvider = Provider<MapLayerBuilder>(
  (ref) => (context, data) => WorldMapLayer(map: data.map, background: data.background),
);

/// The map shown at the centre of the shell, or null when the base has none.
///
/// HOW: the map picked in the map editor ([selectedMapIdProvider]) wins, so the
/// editor and the stage stay in agreement; otherwise the first ROOT map (no
/// parent — a region sub-map is not "the world").
final stageMapProvider = Provider<AsyncValue<MapRow?>>((ref) {
  final selectedId = ref.watch(selectedMapIdProvider);
  return ref.watch(allMapsProvider).whenData((maps) {
    if (maps.isEmpty) return null;
    final selected = maps.where((m) => m.id == selectedId).firstOrNull;
    return selected ?? maps.where((m) => m.parentMapId == null).firstOrNull ?? maps.first;
  });
});

/// Builds [MapLayerData] for [map] with its current background.
MapLayerData mapLayerDataFor(WidgetRef ref, MapRow map) => MapLayerData(
      map: map,
      background: ref.watch(mapBackgroundProvider(map)),
    );
