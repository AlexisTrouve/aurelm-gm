import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/grimoire_palette.dart';
import '../../models/civ_with_stats.dart';
import '../../models/turn_with_entities.dart';
import '../../providers/civilization_provider.dart';
import '../../providers/current_turn_provider.dart';
import '../../widgets/grimoire/grimoire.dart';

/// Home shown at the centre when the base has no map ("mode sans carte").
///
/// WHAT: grimoire background, the civilisations as parchment cards, the latest
/// turns, and an entry to the map importer.
/// HOW: cards and turns open their detail in the shell's right panel
/// (`context.push`), so the home stays visible behind — the same gesture as
/// clicking a place on the map.
class NoMapHome extends ConsumerWidget {
  const NoMapHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final civs = ref.watch(civListProvider).valueOrNull ?? const <CivWithStats>[];
    final turns = ref.watch(recentTurnsProvider).valueOrNull ?? const <TurnWithEntities>[];

    return GrimoireBackground(
      key: const ValueKey('no-map-home'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(36, 28, 36, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Chronique du monde',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 6),
                const Center(child: SizedBox(width: 460, child: OrnateDivider())),
                const SizedBox(height: 22),
                const _ImportMapCallout(),
                const SizedBox(height: 28),
                LayoutBuilder(builder: (context, c) {
                  final civSection = _CivSection(civs: civs);
                  final turnSection = _RecentTurnsSection(turns: turns);
                  if (c.maxWidth < 860) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [civSection, const SizedBox(height: 28), turnSection],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: civSection),
                      const SizedBox(width: 32),
                      Expanded(flex: 2, child: turnSection),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImportMapCallout extends StatelessWidget {
  const _ImportMapCallout();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ParchmentPanel(
      style: ParchmentStyle.glass,
      framed: false,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          Icon(Icons.map_outlined, color: scheme.primary, size: 28),
          const SizedBox(width: 16),
          const Expanded(
            child: Text(
              'Ce monde n\'a pas encore de carte. Importez l\'image d\'une carte : '
              'elle s\'affichera ici, au centre de la chronique.',
              style: TextStyle(color: GrimoireColors.inkLight, height: 1.35),
            ),
          ),
          const SizedBox(width: 16),
          FilledButton.icon(
            key: const ValueKey('home-import-map'),
            // The importer lives in the map editor ("Nouvelle carte" → image).
            onPressed: () => context.go('/map'),
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Importer une carte'),
          ),
        ],
      ),
    );
  }
}

class _CivSection extends StatelessWidget {
  const _CivSection({required this.civs});
  final List<CivWithStats> civs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GrimoireSectionTitle('Civilisations'),
        const SizedBox(height: 14),
        if (civs.isEmpty)
          const _Hint('Aucune civilisation pour l\'instant — lancez une synchronisation '
              'depuis le tableau de bord.')
        else
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [for (final c in civs) _CivCard(data: c)],
          ),
      ],
    );
  }
}

class _CivCard extends StatelessWidget {
  const _CivCard({required this.data});
  final CivWithStats data;

  @override
  Widget build(BuildContext context) {
    final civ = data.civ;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return SizedBox(
      width: 300,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('home-civ-${civ.id}'),
          onTap: () => context.push('/civs/${civ.id}'),
          child: ParchmentPanel(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Initial(civ.name),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            civ.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (civ.playerName != null)
                            Text(
                              'Joueur : ${civ.playerName}',
                              style: TextStyle(color: muted, fontSize: 13),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const OrnateDivider(height: 14),
                const SizedBox(height: 6),
                Text(
                  '${data.turnCount} tour${data.turnCount > 1 ? 's' : ''}  ·  '
                  '${data.entityCount} entité${data.entityCount > 1 ? 's' : ''}',
                  style: TextStyle(color: muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gold-ringed initial standing in for a civ's coat of arms (none in the DB yet).
class _Initial extends StatelessWidget {
  const _Initial(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [GrimoireColors.goldShadow, GrimoireColors.abyss],
        ),
        border: Border.all(color: GrimoireColors.gold, width: 1.4),
      ),
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: const TextStyle(
          fontFamily: GrimoireFonts.serif,
          fontWeight: FontWeight.w700,
          fontSize: 26,
          color: GrimoireColors.goldBright,
        ),
      ),
    );
  }
}

class _RecentTurnsSection extends StatelessWidget {
  const _RecentTurnsSection({required this.turns});
  final List<TurnWithEntities> turns;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GrimoireSectionTitle('Derniers tours'),
        const SizedBox(height: 14),
        ParchmentPanel(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: turns.isEmpty
              ? const _Hint('Aucun tour enregistré.')
              : Column(
                  children: [
                    for (final t in turns)
                      InkWell(
                        key: ValueKey('home-turn-${t.turn.id}'),
                        onTap: () => context.push('/turns/${t.turn.id}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                          child: Row(
                            children: [
                              TurnChip(turnNumber: t.turn.turnNumber),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.turn.title ?? 'Tour ${t.turn.turnNumber}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: GrimoireFonts.serif,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 17,
                                        fontFeatures: GrimoireFonts.liningFigures,
                                      ),
                                    ),
                                    Text(
                                      t.civName,
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          text,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}

/// Centre of the shell when no database is configured yet.
class NoDatabaseHome extends StatelessWidget {
  const NoDatabaseHome({super.key});

  @override
  Widget build(BuildContext context) {
    return GrimoireBackground(
      key: const ValueKey('home-no-db'),
      child: Center(
        child: SizedBox(
          width: 520,
          child: ParchmentPanel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GrimoireSectionTitle('Aucune base de données'),
                const SizedBox(height: 12),
                const Text('Choisissez le fichier aurelm.db dans les paramètres.'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => context.go('/settings'),
                  icon: const Icon(Icons.settings),
                  label: const Text('Ouvrir les paramètres'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
