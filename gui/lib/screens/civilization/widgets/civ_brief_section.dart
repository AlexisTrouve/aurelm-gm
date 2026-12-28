import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database.dart';
import '../../../providers/civilization_provider.dart';
import '../../../widgets/common/show_more_list.dart';
import '../../../widgets/grimoire/grimoire.dart';

/// "Historique récent": the detailed summaries of the latest turns, newest first,
/// so the GM can pick the civilization back up without opening its turns.
///
/// Only the newest one shows at first: five of them would push the relations two
/// screens down. The section folds, and is absent when no turn is summarized yet.
/// E2E keys: `civ-brief-toggle`, `civ-brief-<turn id>`.
class CivBriefSection extends ConsumerStatefulWidget {
  const CivBriefSection({super.key, required this.civId});

  final int civId;

  @override
  ConsumerState<CivBriefSection> createState() => _CivBriefSectionState();
}

class _CivBriefSectionState extends ConsumerState<CivBriefSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final turns = ref.watch(civBriefProvider(widget.civId)).valueOrNull ?? [];
    if (turns.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GrimoireSectionTitle(
            'Historique récent',
            trailing: SheetAction(
              key: const ValueKey('civ-brief-toggle'),
              icon: _open ? Icons.expand_less : Icons.expand_more,
              tooltip: _open ? 'Replier' : 'Déplier',
              onPressed: () => setState(() => _open = !_open),
            ),
          ),
          if (_open)
            ShowMoreList(
              initial: 1,
              moreLabel: (n) => 'Voir les $n tours précédents',
              children: [
                for (final t in turns) _TurnBrief(key: ValueKey('civ-brief-${t.id}'), turn: t),
              ],
            ),
        ],
      ),
    );
  }
}

class _TurnBrief extends StatelessWidget {
  const _TurnBrief({super.key, required this.turn});

  final TurnRow turn;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TurnChip(turnNumber: turn.turnNumber),
            const SizedBox(height: 6),
            // The provider only returns turns that have one.
            Text(turn.detailedSummary!, style: const TextStyle(fontSize: 14.5, height: 1.55)),
          ],
        ),
      );
}
