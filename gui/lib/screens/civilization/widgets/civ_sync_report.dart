import 'package:flutter/material.dart';

import '../../../models/pending_sync.dart';
import '../../../widgets/common/show_more_list.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'civ_sheet_parts.dart';

/// What a check of the Discord channel found: counts, detected turns to import one
/// by one or all together, and the GM's account to designate when none is known.
///
/// Display only; the owner runs the actions.
/// E2E keys: `civ-sync-import-all`, `civ-sync-import-<index>`, `civ-sync-gm-<id>`.
class CivSyncReport extends StatelessWidget {
  const CivSyncReport({
    super.key,
    required this.pending,
    required this.onAssignGm,
    required this.onImportTurn,
    required this.onImportAll,
  });

  final PendingSync pending;
  final ValueChanged<PendingAuthor> onAssignGm;

  /// Receives the turn's position in [PendingSync.turns].
  final ValueChanged<int> onImportTurn;
  final VoidCallback onImportAll;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.18),
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              InkTag(countOf(pending.newMessages, 'message')),
              InkTag('${countOf(pending.gmTurns, 'tour')} du MJ'),
              InkTag('${countOf(pending.playerTurns, 'réponse')} du joueur'),
            ],
          ),
          if (pending.needsGmAuthor) ..._gmPicker(scheme),
          if (pending.turns.isNotEmpty)
            ShowMoreList(
              initial: 4,
              moreLabel: (n) => 'Voir les $n autres tours',
              children: [for (final (i, t) in pending.turns.indexed) _turn(i, t)],
            ),
          const SizedBox(height: 10),
          if (pending.newMessages > 0)
            FilledButton.icon(
              key: const ValueKey('civ-sync-import-all'),
              onPressed: onImportAll,
              icon: const Icon(Icons.download, size: 18),
              label: Text('Tout importer (${countOf(pending.gmTurns, 'tour')} du MJ)'),
            )
          else
            const MutedText('Aucun nouveau message à importer.'),
        ],
      ),
    );
  }

  Widget _turn(int index, PendingTurn t) => CivSheetRow(
        title: t.author,
        leading: InkTag(t.isGm ? 'MJ' : 'PJ'),
        leadingWidth: 44,
        lines: [
          MutedText(t.preview, maxLines: 2),
          MutedText(countOf(t.messageCount, 'message'), italic: true),
        ],
        trailing: SheetAction(
          key: ValueKey('civ-sync-import-$index'),
          icon: Icons.download,
          tooltip: 'Importer ce tour',
          onPressed: () => onImportTurn(index),
        ),
      );

  List<Widget> _gmPicker(ColorScheme scheme) => [
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(Icons.warning_amber, size: 18, color: scheme.error),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Aucun compte MJ reconnu. Lequel est le vôtre ?'),
            ),
          ],
        ),
        for (final a in pending.authors)
          CivSheetRow(
            title: a.name,
            leading: RowMedallion(a.isGm ? Icons.shield : Icons.person),
            lines: [MutedText('ID : ${a.id}')],
            trailing: a.isGm
                ? const StatusSeal(label: 'MJ', tone: SealTone.success)
                : TextButton(
                    key: ValueKey('civ-sync-gm-${a.id}'),
                    onPressed: () => onAssignGm(a),
                    child: const Text("C'est le MJ"),
                  ),
          ),
      ];
}
