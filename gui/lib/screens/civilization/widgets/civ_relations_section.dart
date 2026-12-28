import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/civ_relations_repository.dart';
import '../../../providers/civilization_provider.dart';
import '../../../providers/database_provider.dart';
import '../../../widgets/common/gm_lock_toggle.dart';
import '../../../widgets/common/show_more_list.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'civ_sheet_parts.dart';

/// How this civilization sees the others, then how they see it. The two are
/// separate rows in the DB: an opinion is one-sided, and may not be returned.
///
/// A row opens the relation's own sheet (its mentions turn by turn).
/// E2E keys: `civ-relation-<id>`, `civ-relation-lock-<id>`.
class CivRelationsSection extends ConsumerWidget {
  const CivRelationsSection({super.key, required this.civId});

  final int civId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GrimoireSectionTitle('Relations'),
          CivAsyncList(
            value: ref.watch(civRelationsProvider(civId)),
            empty: 'Aucune relation connue',
            error: 'Relations illisibles',
            builder: (relations) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._group(ref, 'Son regard sur les autres',
                    [for (final r in relations) if (r.sourceCivId == civId) r]),
                ..._group(ref, 'Le regard des autres',
                    [for (final r in relations) if (r.targetCivId == civId) r]),
              ],
            ),
          ),
        ],
      );

  List<Widget> _group(WidgetRef ref, String title, List<CivRelation> relations) => [
        if (relations.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: MutedText(title),
          ),
          ShowMoreList(
            initial: 4,
            moreLabel: (n) => 'Voir les $n autres relations',
            children: [
              for (final r in relations)
                _RelationRow(
                  key: ValueKey('civ-relation-${r.id}'),
                  relation: r,
                  otherName: r.sourceCivId == civId ? r.targetCivName : r.sourceCivName,
                  onToggleLock: () => _toggleLock(ref, r),
                ),
            ],
          ),
        ],
      ];

  Future<void> _toggleLock(WidgetRef ref, CivRelation r) async {
    final db = ref.read(databaseProvider);
    if (db == null) return;
    await CivRelationsRepository(db).setGmLock(r.id, locked: !r.gmLock);
    // Raw SQL write: Drift does not see it by itself.
    ref.invalidate(civRelationsProvider(civId));
  }
}

class _RelationRow extends StatelessWidget {
  const _RelationRow({
    super.key,
    required this.relation,
    required this.otherName,
    required this.onToggleLock,
  });

  final CivRelation relation;
  final String otherName;
  final VoidCallback onToggleLock;

  // Stored opinion → French label and wax colour.
  static const _opinions = {
    'allied': ('Allié', SealTone.success),
    'friendly': ('Favorable', SealTone.success),
    'neutral': ('Neutre', SealTone.neutral),
    'suspicious': ('Méfiant', SealTone.active),
    'hostile': ('Hostile', SealTone.danger),
    'unknown': ('Inconnu', SealTone.info),
  };

  @override
  Widget build(BuildContext context) {
    final (label, tone) = _opinions[relation.opinion] ?? (relation.opinion, SealTone.info);
    final description = relation.description ?? '';
    final footer = [
      if (relation.mentionCount > 0) countOf(relation.mentionCount, 'mention'),
      if (relation.lastTurnNumber != null) 'dernière au tour ${relation.lastTurnNumber}',
    ].join('  ·  ');
    return CivSheetRow(
      title: otherName,
      leading: const RowMedallion(Icons.public),
      trailing: GmLockToggle(
        key: ValueKey('civ-relation-lock-${relation.id}'),
        locked: relation.gmLock,
        fieldLabel: 'la relation avec $otherName',
        onLock: onToggleLock,
        onUnlock: onToggleLock,
      ),
      lines: [
        const SizedBox(height: 4),
        StatusSeal(label: label, tone: tone),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(description, style: const TextStyle(fontSize: 14, height: 1.5)),
        ],
        if (relation.treaties.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final t in relation.treaties) InkTag(t)],
          ),
        ],
        if (footer.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 4), child: MutedText(footer)),
      ],
      onTap: () => context.push('/civs/relations/${relation.id}'),
    );
  }
}
