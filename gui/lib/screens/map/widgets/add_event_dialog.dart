import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';

import '../../../data/daos/turn_dao.dart';
import '../../../data/database.dart';
import '../../home/world_map/event_kind.dart';

/// "Ajouter un événement" on one cell of the map editor.
///
/// WHAT: text, kind and turn of a new `map_cell_events` row.
/// WHY the turn: the home map shows the events known at the turn picked on the
/// ribbon; an event without one only shows in the present.
/// HOW: turns are numbered per civ, so each choice names its civ. The default is the
/// latest turn of the civ holding the cell, else the latest of the base — the same
/// rule as the agent's map tools (bot/map_events.py).
class AddEventDialog extends StatefulWidget {
  const AddEventDialog({
    super.key,
    required this.db,
    required this.mapId,
    required this.coord,
    required this.turns,
    this.civId,
  });

  final AurelmDatabase db;
  final int mapId;
  final ({int q, int r}) coord;

  /// Latest first, as returned by [TurnDao.listTurnChoices].
  final List<TurnChoice> turns;

  /// The civ controlling the cell, if any.
  final int? civId;

  static Future<void> show(
    BuildContext context, {
    required AurelmDatabase db,
    required int mapId,
    required ({int q, int r}) coord,
    int? civId,
  }) async {
    final turns = await db.turnDao.listTurnChoices();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AddEventDialog(
          db: db, mapId: mapId, coord: coord, turns: turns, civId: civId),
    );
  }

  @override
  State<AddEventDialog> createState() => _AddEventDialogState();
}

class _AddEventDialogState extends State<AddEventDialog> {
  final _description = TextEditingController();
  EventKind _kind = EventKind.note;
  late int? _turnId =
      (widget.turns.where((t) => t.civId == widget.civId).firstOrNull ??
              widget.turns.firstOrNull)
          ?.id;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _description.text.trim();
    if (text.isEmpty) return;
    await widget.db.mapDao.insertCellEvent(MapCellEventsCompanion(
      mapId: Value(widget.mapId),
      q: Value(widget.coord.q),
      r: Value(widget.coord.r),
      turnId: Value(_turnId),
      description: Value(text),
      eventType: Value(_kind.name),
    ));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ajouter un événement'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('add-event-description'),
              controller: _description,
              decoration: const InputDecoration(labelText: 'Description'),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<EventKind>(
              value: _kind,
              decoration: const InputDecoration(labelText: 'Type'),
              items: [
                for (final k in EventKind.values)
                  DropdownMenuItem(
                    value: k,
                    child: Row(children: [
                      EventGlyph(kind: k, size: 24),
                      const SizedBox(width: 10),
                      Text(k.label),
                    ]),
                  ),
              ],
              onChanged: (k) => setState(() => _kind = k ?? EventKind.note),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              key: const ValueKey('add-event-turn'),
              value: _turnId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tour'),
              items: [
                for (final t in widget.turns)
                  DropdownMenuItem(
                    value: t.id,
                    child: Text('T${t.number} · ${t.civName}',
                        overflow: TextOverflow.ellipsis),
                  ),
                const DropdownMenuItem(value: null, child: Text('Sans tour')),
              ],
              onChanged: (id) => setState(() => _turnId = id),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const ValueKey('add-event-save'),
          onPressed: _save,
          child: const Text('Ajouter'),
        ),
      ],
    );
  }
}
