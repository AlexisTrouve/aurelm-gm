import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/labels/domain_labels.dart';
import '../../../models/entity_with_details.dart';
import '../../../widgets/common/entity_type_icon.dart';
import '../../../widgets/grimoire/grimoire.dart';

/// The entities mentioned in the turn, most mentioned first; each opens its sheet.
/// Absent when the turn mentions none.
///
/// WHY tags and not one row each: a turn easily names twenty of them, and the list
/// must not outweigh the text it indexes.
/// E2E keys: `turn-entity-<entity id>`.
class TurnEntities extends StatelessWidget {
  const TurnEntities({super.key, required this.entities});

  final List<EntityWithDetails> entities;

  @override
  Widget build(BuildContext context) {
    if (entities.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GrimoireSectionTitle('Entités du tour'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final e in entities) _EntityTag(e)],
          ),
        ],
      ),
    );
  }
}

/// An ink tag led by the entity's type glyph.
class _EntityTag extends StatelessWidget {
  const _EntityTag(this.details);

  final EntityWithDetails details;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entity = details.entity;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(3),
      side: BorderSide(color: scheme.outline.withValues(alpha: 0.6)),
    );
    return Tooltip(
      message: DomainLabels.entityType(entity.entityType),
      child: Material(
        color: Colors.transparent,
        shape: shape,
        child: InkWell(
          key: ValueKey('turn-entity-${entity.id}'),
          customBorder: shape,
          onTap: () => context.push('/entities/${entity.id}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EntityTypeIcon.iconFor(entity.entityType), size: 14, color: scheme.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(entity.canonicalName,
                      style: TextStyle(fontSize: 13, height: 1.3, color: scheme.onSurface)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
