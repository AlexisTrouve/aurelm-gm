import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/grimoire_palette.dart';
import '../../../data/database.dart';
import '../../../models/subject_with_details.dart';
import '../../../widgets/grimoire/grimoire.dart';
import '../subject_wording.dart';

/// The options the GM offered, in order, the picked one stamped with a seal.
///
/// WHY two seals: while the subject is open, the best attempt is only the
/// pipeline's guess — "Pressentie", not "Retenue".
/// E2E keys: `subject-option-<option id>`.
class SubjectOptionList extends StatelessWidget {
  const SubjectOptionList({super.key, required this.detail});

  final SubjectDetail detail;

  @override
  Widget build(BuildContext context) {
    final best = detail.bestResolution;
    final picked = best == null ? null : detail.optionOf(best);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final option in detail.options)
          _OptionRow(
            key: ValueKey('subject-option-${option.id}'),
            option: option,
            seal: option != picked
                ? null
                : detail.isResolved
                    ? StatusSeal(
                        label: 'Retenue au T${detail.bestResolutionTurnNumber}',
                        tone: SealTone.success)
                    : const StatusSeal(label: 'Pressentie', tone: SealTone.active),
          ),
      ],
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({super.key, required this.option, this.seal});

  final SubjectOptionRow option;
  final StatusSeal? seal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wax = seal?.tone.wax;
    final description = option.description;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: wax?.withValues(alpha: 0.10),
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(right: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: wax ?? scheme.primaryContainer.withValues(alpha: 0.5),
              border: Border.all(color: wax ?? scheme.outline),
            ),
            child: Text(
              '${option.optionNumber}',
              style: TextStyle(
                fontFamily: GrimoireFonts.serif,
                fontWeight: FontWeight.w700,
                fontSize: 16,
                height: 1,
                fontFeatures: GrimoireFonts.liningFigures,
                color: wax == null ? scheme.primary : GrimoireColors.abyss,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.label,
                  style: const TextStyle(
                    fontFamily: GrimoireFonts.serif,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    height: 1.2,
                    fontFeatures: GrimoireFonts.liningFigures,
                  ),
                ),
                if (description != null && description.isNotEmpty)
                  Text(
                    description,
                    style: TextStyle(
                        fontSize: 12.5, height: 1.4, color: scheme.onSurfaceVariant),
                  ),
                if (seal != null || option.isLibre)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (seal != null) seal!,
                        if (option.isLibre) const InkTag('réponse libre'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
