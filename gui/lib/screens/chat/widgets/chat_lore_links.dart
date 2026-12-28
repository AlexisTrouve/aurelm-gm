import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/database_provider.dart';
import '../../../providers/side_panel_provider.dart';
import '../../../utils/lore_linker.dart';

/// Opens a `lore://<type>/<id>` link of an answer in the side panel, so the
/// conversation stays on screen. Any other link is ignored.
Future<void> openLoreLink(BuildContext context, WidgetRef ref, String href) async {
  final uri = Uri.tryParse(href);
  if (uri == null || uri.scheme != 'lore') return;
  final type = LoreLinkType.values.asNameMap()[uri.host];
  final id = int.tryParse(uri.pathSegments.lastOrNull ?? '');
  if (type == null || id == null) return;

  final panel = ref.read(sidePanelProvider.notifier);
  // A negative turn id is a turn NUMBER shared by several civilizations.
  final target = type == LoreLinkType.turn && id < 0
      ? await _pickTurn(context, ref, -id)
      : id;
  if (target != null) panel.open(SidePanelItem(type: type, id: target));
}

/// Turn id for [turnNumber]; asks which civilization when several have played it.
/// E2E key: `chat-turn-civ-<turn id>`.
Future<int?> _pickTurn(BuildContext context, WidgetRef ref, int turnNumber) async {
  final db = ref.read(databaseProvider);
  if (db == null) return null;
  final rows = await db.customSelect(
    '''
    SELECT t.id, c.name AS civ_name
    FROM turn_turns t
    JOIN civ_civilizations c ON c.id = t.civ_id
    WHERE t.turn_number = ?
    ORDER BY c.name
    ''',
    variables: [Variable<int>(turnNumber)],
    readsFrom: {db.turnTurns, db.civCivilizations},
  ).get();
  if (rows.length < 2) return rows.firstOrNull?.read<int>('id');
  if (!context.mounted) return null;
  return showDialog<int>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text('Tour $turnNumber : quelle civilisation ?'),
      children: [
        for (final row in rows)
          SimpleDialogOption(
            key: ValueKey('chat-turn-civ-${row.read<int>('id')}'),
            onPressed: () => Navigator.pop(ctx, row.read<int>('id')),
            child: Text(row.read<String>('civ_name')),
          ),
      ],
    ),
  );
}
