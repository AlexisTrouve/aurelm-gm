import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/subject_with_details.dart';
import '../../../widgets/grimoire/grimoire.dart';
import '../subject_wording.dart';

/// The sheet's at-a-glance block: status seal, category and civ, then a band saying
/// who waits for whom and, once resolved, what was decided and on which turn.
///
/// E2E keys: `subject-source-turn`, `subject-outcome-turn`.
class SubjectSummary extends StatelessWidget {
  const SubjectSummary({super.key, required this.detail});

  final SubjectDetail detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = detail.subject;
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    final tone = SubjectWording.tone(s.status);
    final outcome = detail.isResolved ? detail.bestResolution : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusSeal(label: SubjectWording.statuses[s.status] ?? s.status, tone: tone),
            Text(
              '${SubjectWording.categories[s.category] ?? s.category}  ·  ${detail.civName}',
              style: muted,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 10),
          decoration: BoxDecoration(
            color: tone.wax.withValues(alpha: 0.10),
            border: Border(left: BorderSide(color: tone.wax, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                SubjectWording.directions[s.direction] ?? s.direction,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: scheme.primary),
              ),
              Text(
                SubjectWording.situation(s),
                style: const TextStyle(
                  fontFamily: GrimoireFonts.serif,
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                  height: 1.25,
                ),
              ),
              if (outcome != null) ...[
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TurnChip(
                      key: const ValueKey('subject-outcome-turn'),
                      turnNumber: detail.bestResolutionTurnNumber,
                      onTap: () => context.push(
                        '/turns/${outcome.resolvedByTurnId}',
                        extra: {'highlight': outcome.turnHighlight},
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          detail.optionOf(outcome)?.label ?? outcome.resolutionText,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, height: 1.4),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        // 0 = created by the GM in the app, tied to no turn.
        if (detail.sourceTurnId == 0)
          Text('Ajoutée par le MJ, hors des tours', style: muted)
        else
          Row(
            children: [
              Text('Soulevée au', style: muted),
              const SizedBox(width: 8),
              TurnChip(
                key: const ValueKey('subject-source-turn'),
                turnNumber: detail.sourceTurnNumber,
                onTap: () => context.push(
                  '/turns/${detail.sourceTurnId}',
                  extra: {'highlight': s.turnHighlight},
                ),
              ),
            ],
          ),
      ],
    );
  }
}
