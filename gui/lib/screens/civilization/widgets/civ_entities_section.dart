import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/labels/domain_labels.dart';
import '../../../providers/entity_provider.dart';
import '../../../widgets/common/entity_type_icon.dart';
import '../../../widgets/common/show_more_list.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'civ_sheet_parts.dart';

/// The most mentioned entities of the civilization, then how many it has of each
/// type.
///
/// E2E keys: `civ-entities-all`, `civ-entity-<id>`, `civ-breakdown-<type>`.
class CivEntitiesSection extends ConsumerWidget {
  const CivEntitiesSection({super.key, required this.civId});

  final int civId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GrimoireSectionTitle(
            'Entités marquantes',
            trailing: SeeAllButton(
              key: const ValueKey('civ-entities-all'),
              onPressed: () => openBrowserForCiv(context, ref, '/entities', civId),
            ),
          ),
          CivAsyncList(
            value: ref.watch(topEntitiesProvider(civId)),
            empty: 'Aucune entité',
            error: 'Entités illisibles',
            builder: (entities) => ShowMoreList(
              initial: 5,
              moreLabel: (n) => 'Voir les $n suivantes',
              children: [
                for (final e in entities)
                  CivSheetRow(
                    key: ValueKey('civ-entity-${e.entity.id}'),
                    title: e.entity.canonicalName,
                    leading: RowMedallion(EntityTypeIcon.iconFor(e.entity.entityType)),
                    lines: [
                      MutedText('${DomainLabels.entityType(e.entity.entityType)}  ·  '
                          '${countOf(e.mentionCount, 'mention')}'),
                    ],
                    onTap: () => context.push('/entities/${e.entity.id}'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const GrimoireSectionTitle('Répartition des entités'),
          const SizedBox(height: 6),
          CivAsyncList(
            value: ref.watch(entityTypeBreakdownProvider(civId)).whenData(
                (counts) => counts.entries.toList()..sort((a, b) => b.value - a.value)),
            empty: 'Aucune entité',
            error: 'Répartition illisible',
            builder: (counts) => Column(
              children: [
                for (final c in counts)
                  _TypeBar(
                    key: ValueKey('civ-breakdown-${c.key}'),
                    type: c.key,
                    count: c.value,
                    // Sorted: the first type is the longest bar.
                    share: c.value / counts.first.value,
                  ),
              ],
            ),
          ),
        ],
      );
}

/// One type of the breakdown: glyph, name, bar, count.
///
/// WHY horizontal bars: ten vertical ones cannot carry readable type names in a
/// 440 px column.
class _TypeBar extends StatelessWidget {
  const _TypeBar({super.key, required this.type, required this.count, required this.share});

  final String type;
  final int count;

  /// Length relative to the most frequent type, in 0..1.
  final double share;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(EntityTypeIcon.iconFor(type), size: 16, color: scheme.primary),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: Text(DomainLabels.entityType(type),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: share,
              minHeight: 8,
              color: scheme.primary,
              backgroundColor: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          SizedBox(
            width: 44,
            child: Text('$count', textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
