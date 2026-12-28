import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../providers/civilization_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'civ_sheet_parts.dart';

/// The latest turns of the civilization; each opens its own sheet.
///
/// E2E keys: `civ-turns-all`, `civ-turn-<id>`.
class CivTurnsSection extends ConsumerWidget {
  const CivTurnsSection({super.key, required this.civId});

  final int civId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GrimoireSectionTitle(
            'Tours récents',
            trailing: SeeAllButton(
              key: const ValueKey('civ-turns-all'),
              onPressed: () => openBrowserForCiv(context, ref, '/timeline', civId),
            ),
          ),
          CivAsyncList(
            value: ref.watch(civRecentTurnsProvider(civId)),
            empty: 'Aucun tour enregistré',
            error: 'Tours illisibles',
            builder: (turns) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in turns)
                  CivSheetRow(
                    key: ValueKey('civ-turn-${t.turn.id}'),
                    title: t.turn.title ?? 'Tour ${t.turn.turnNumber}',
                    leading: TurnChip(turnNumber: t.turn.turnNumber),
                    leadingWidth: 62,
                    lines: [
                      if (t.turn.summary != null) MutedText(t.turn.summary!, maxLines: 2),
                      MutedText(countOf(t.entityCount, 'entité'), italic: true),
                    ],
                    onTap: () => context.push('/turns/${t.turn.id}'),
                  ),
              ],
            ),
          ),
        ],
      );
}
