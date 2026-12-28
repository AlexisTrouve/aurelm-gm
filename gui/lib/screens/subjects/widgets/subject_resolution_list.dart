import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/subject_with_details.dart';
import '../../../widgets/common/show_more_list.dart';
import '../../../widgets/grimoire/grimoire.dart';
import '../subject_wording.dart';
import 'subject_quote.dart';

/// Every answer the pipeline believed it found, best confidence first — the weak
/// ones included, so the GM can judge the match rather than trust it.
///
/// E2E keys: `resolution-<id>`, `resolution-turn-<id>`, `resolution-quote-<id>`.
class SubjectResolutionList extends StatelessWidget {
  const SubjectResolutionList({super.key, required this.detail});

  final SubjectDetail detail;

  @override
  Widget build(BuildContext context) {
    if (detail.allResolutions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text('Aucune résolution détectée',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
    }
    return ShowMoreList(
      initial: 5,
      moreLabel: (n) => 'Voir les $n autres tentatives',
      children: [
        for (final r in detail.allResolutions)
          _ResolutionRow(
            key: ValueKey('resolution-${r.resolution.id}'),
            attempt: r,
            optionLabel: detail.optionOf(r.resolution)?.label,
            retained: detail.isResolved && detail.bestResolution?.id == r.resolution.id,
          ),
      ],
    );
  }
}

class _ResolutionRow extends StatelessWidget {
  const _ResolutionRow({
    super.key,
    required this.attempt,
    required this.optionLabel,
    required this.retained,
  });

  final ResolutionWithTurn attempt;
  final String? optionLabel;
  final bool retained;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = attempt.resolution;
    final quote = r.sourceQuote;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Same fixed column as the entity sheet's mentions.
          SizedBox(
            width: 62,
            child: Align(
              alignment: Alignment.topLeft,
              child: TurnChip(
                key: ValueKey('resolution-turn-${r.id}'),
                turnNumber: attempt.turnNumber,
                onTap: () => context.push(
                  '/turns/${attempt.turnId}',
                  extra: {'highlight': r.turnHighlight},
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Confidence(r.confidence),
                if (retained)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: StatusSeal(label: 'Retenue', tone: SealTone.success),
                  ),
                if (optionLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      optionLabel!,
                      style: const TextStyle(
                        fontFamily: GrimoireFonts.serif,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                        height: 1.25,
                        fontFeatures: GrimoireFonts.liningFigures,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(r.resolutionText,
                      style: const TextStyle(fontSize: 14, height: 1.5)),
                ),
                if (quote != null && quote.isNotEmpty)
                  SubjectQuote(quote, key: ValueKey('resolution-quote-${r.id}')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Confiance 85 %" and its gauge; the wax tone follows the pipeline's own
/// thresholds (0.7 = strong enough to resolve a subject).
class _Confidence extends StatelessWidget {
  const _Confidence(this.value);

  final double value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = (value * 100).round();
    final tone = percent >= 70
        ? SealTone.success
        : percent >= 40
            ? SealTone.active
            : SealTone.danger;
    return Row(
      children: [
        Text('Confiance $percent\u00A0%',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        const SizedBox(width: 10),
        Expanded(
          child: LinearProgressIndicator(
            value: value,
            minHeight: 5,
            borderRadius: BorderRadius.circular(3),
            backgroundColor: scheme.outlineVariant,
            color: tone.wax,
          ),
        ),
      ],
    );
  }
}
