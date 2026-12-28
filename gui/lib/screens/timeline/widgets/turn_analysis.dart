import 'package:flutter/material.dart';

import '../../../data/database.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'turn_fields.dart';

/// What the pipeline deduced from the turn: themes, era, level of the fantastic,
/// what is new, and the player's strategy. Absent when there is nothing.
class TurnAnalysis extends StatelessWidget {
  const TurnAnalysis({super.key, required this.turn});

  final TurnRow turn;

  @override
  Widget build(BuildContext context) {
    final novelty = turn.noveltySummary ?? '';
    final rows = [
      if (turn.themes.isNotEmpty) _Finding('Thèmes', tags: turn.themes),
      if (turn.techEra != null) _Finding('Époque', tags: [turn.techEra!]),
      if (turn.fantasyLevel != null) _Finding('Surnaturel', tags: [turn.fantasyLevel!]),
      if (novelty.isNotEmpty) _Finding('Nouveautés', text: novelty),
      if (turn.strategyText != null || turn.orientations.isNotEmpty)
        _Finding('Stratégie du joueur', text: turn.strategyText, tags: turn.orientations),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [const GrimoireSectionTitle('Analyse'), ...rows],
      ),
    );
  }
}

/// One deduction: its label in a fixed column, then prose and/or tags.
class _Finding extends StatelessWidget {
  const _Finding(this.label, {this.text, this.tags = const []});

  final String label;
  final String? text;
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(label,
                style: TextStyle(fontSize: 12.5, height: 1.5, color: scheme.primary)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (text != null)
                  Text(text!, style: const TextStyle(fontSize: 14, height: 1.5)),
                if (text != null && tags.isNotEmpty) const SizedBox(height: 6),
                if (tags.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final t in tags) InkTag(TurnLabels.word(t))],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
