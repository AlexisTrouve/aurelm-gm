import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/grimoire_palette.dart';
import '../../data/database.dart';
import '../../providers/database_provider.dart';
import '../../widgets/common/error_view.dart';
import '../../widgets/grimoire/grimoire.dart';
import 'map_layer.dart';
import 'no_map_home.dart';

/// The centre of the shell: the world map, or the grimoire home when there is none.
///
/// WHAT: always mounted BEHIND the shell's navigator, so home and detail-panel
/// routes (which are transparent) show it, and full-frame screens cover it.
/// WHY the map-less fallback lives here: an empty centre is a dead screen; a base
/// without a map is the normal state for a text-only game, so it gets a real home
/// (civilisations, latest turns, an entry to import a map).
class MapStage extends ConsumerWidget {
  const MapStage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(databaseProvider) == null) return const NoDatabaseHome();

    final stageMap = ref.watch(stageMapProvider);
    // Until the maps stream answers we paint the bare background — never flash the
    // map-less home for a frame on a base that does have a map.
    final map = stageMap.valueOrNull;
    if (stageMap.isLoading && map == null) return const GrimoireBackground();
    // A failed read is NOT "no map": say so, or the GM would re-import a map that exists.
    if (stageMap.hasError && map == null) {
      return GrimoireBackground(
        key: const ValueKey('map-stage-error'),
        child: ErrorView(message: 'Lecture des cartes impossible : ${stageMap.error}'),
      );
    }
    if (map == null) return const NoMapHome();

    final builder = ref.watch(mapLayerBuilderProvider);
    return Stack(
      key: const ValueKey('map-stage-map'),
      fit: StackFit.expand,
      children: [
        builder(context, mapLayerDataFor(ref, map)),
        // Floating legend card — the translucent-panel-over-map look of mock-up 3.
        Positioned(left: 16, top: 16, child: _MapLegend(map: map)),
      ],
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.map});
  final MapRow map;

  @override
  Widget build(BuildContext context) {
    return ParchmentPanel(
      style: ParchmentStyle.glass,
      framed: false,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            map.name,
            style: const TextStyle(
              fontFamily: GrimoireFonts.serif,
              fontWeight: FontWeight.w600,
              fontSize: 20,
              color: GrimoireColors.goldBright,
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: const ValueKey('map-stage-open-editor'),
            tooltip: 'Atelier de carte',
            icon: const Icon(Icons.edit_location_alt_outlined, size: 20),
            color: GrimoireColors.gold,
            onPressed: () => context.go('/map'),
          ),
        ],
      ),
    );
  }
}
