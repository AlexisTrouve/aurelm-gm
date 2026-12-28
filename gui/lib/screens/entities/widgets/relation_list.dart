import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/labels/domain_labels.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/daos/relation_dao.dart';
import '../../../providers/entity_provider.dart';
import '../../../widgets/common/entity_type_icon.dart';
import '../../../widgets/common/show_more_list.dart';

/// The relations of an entity: the other side's name, its role in italics on the
/// right, and the pipeline's explanation underneath. A row opens the other sheet.
///
/// E2E keys: `relation-<relation id>`.
class RelationList extends ConsumerWidget {
  final int entityId;

  const RelationList({super.key, required this.entityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return ref.watch(entityRelationsProvider(entityId)).when(
          loading: () => const SizedBox(height: 24),
          error: (_, __) => Text('Relations illisibles', style: muted),
          data: (relations) {
            if (relations.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('Aucune relation', style: muted),
              );
            }
            // The entity's own links first, then the ones pointing at it.
            final ordered = [
              ...relations.where((r) => r.isOutgoing),
              ...relations.where((r) => !r.isOutgoing),
            ];
            return ShowMoreList(
              initial: 6,
              moreLabel: (n) => 'Voir les $n autres relations',
              children: [
                for (final r in ordered)
                  _RelationRow(key: ValueKey('relation-${r.relation.id}'), relation: r),
              ],
            );
          },
        );
  }
}

class _RelationRow extends StatelessWidget {
  final RelationWithNames relation;

  const _RelationRow({super.key, required this.relation});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final description = relation.relation.description;
    return InkWell(
      onTap: () => context.push('/entities/${relation.relatedEntityId}'),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 26,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primaryContainer.withValues(alpha: 0.5),
                border: Border.all(color: scheme.outline),
              ),
              child: Icon(EntityTypeIcon.iconFor(relation.relatedType ?? ''),
                  size: 14, color: scheme.primary),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          relation.relatedName,
                          style: const TextStyle(
                            fontFamily: GrimoireFonts.serif,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            height: 1.2,
                            fontFeatures: GrimoireFonts.liningFigures,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Text(
                          DomainLabels.relationRole(relation.relation.relationType,
                              outgoing: relation.isOutgoing),
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontFamily: GrimoireFonts.serif,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (description != null && description.isNotEmpty)
                    Text(
                      description,
                      style: TextStyle(
                          fontSize: 12.5, height: 1.4, color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
