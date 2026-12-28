import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database.dart';
import '../../../providers/database_provider.dart';
import '../../../providers/turn_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'turn_fields.dart';

/// Edit mode of the turn sheet: title, summary, themes, player strategy.
///
/// WHY its own widget: the draft only lives while editing, so mounting/unmounting
/// this widget IS entering/leaving edit mode, as for the entity sheet.
/// HOW: everything is written on save; [onClose] runs on cancel and after a save.
class TurnEditForm extends ConsumerStatefulWidget {
  const TurnEditForm({super.key, required this.turn, required this.onClose});

  final TurnRow turn;
  final VoidCallback onClose;

  @override
  ConsumerState<TurnEditForm> createState() => _TurnEditFormState();
}

class _TurnEditFormState extends ConsumerState<TurnEditForm> {
  late final _title = TextEditingController(text: widget.turn.title);
  late final _summary = TextEditingController(text: widget.turn.summary);
  late final _strategy = TextEditingController(text: widget.turn.strategyText);
  late List<String> _themes = widget.turn.themes;
  late List<String> _orientations = widget.turn.orientations;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _strategy.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final db = ref.read(databaseProvider);
    if (db == null) return;
    setState(() => _saving = true);
    try {
      final id = widget.turn.id;
      await db.turnDao.updateTurn(
        turnId: id,
        title: _title.text.trim(),
        summary: _summary.text.trim(),
        thematicTags: _themes,
        playerStrategy: _strategy.text.trim(),
        strategyTags: _orientations,
      );
      // What the GM has written is protected from the next pipeline run; a field
      // left empty stays open for the pipeline to fill.
      await db.turnDao.updateGmFields(id, {
        ...?ref.read(turnGmFieldsProvider(id)).valueOrNull,
        if (_summary.text.trim().isNotEmpty) 'summary',
        if (_themes.isNotEmpty) 'thematic_tags',
        // The pipeline writes prose and orientations together, and only looks at
        // this lock before doing so.
        if (_strategy.text.trim().isNotEmpty || _orientations.isNotEmpty) 'player_strategy',
        if (_orientations.isNotEmpty) 'strategy_tags',
      });
      ref.invalidate(turnTagsProvider); // one-shot query behind the theme lists
      if (mounted) widget.onClose();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          children: [
            SheetHeader(
              title: 'Modifier le tour ${widget.turn.turnNumber}',
              leading: SheetAction(
                key: const ValueKey('turn-edit-cancel'),
                icon: Icons.close,
                tooltip: 'Annuler',
                onPressed: widget.onClose,
              ),
              actions: [
                FilledButton(
                  key: const ValueKey('turn-edit-save'),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Enregistrer'),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _buildFields(),
                ),
              ),
            ),
          ],
        ),
      );

  List<Widget> _buildFields() => [
        TextField(
          key: const ValueKey('turn-edit-title'),
          controller: _title,
          decoration: const InputDecoration(labelText: 'Titre'),
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('turn-edit-summary'),
          controller: _summary,
          decoration:
              const InputDecoration(labelText: 'Résumé', alignLabelWithHint: true),
          minLines: 4,
          maxLines: 12,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 24),
        const GrimoireSectionTitle('Thèmes'),
        _TagsEditor(
          name: 'theme',
          hint: '+ Ajouter un thème',
          tags: _themes,
          vocabulary: ref.watch(turnTagsProvider).valueOrNull ?? const [],
          onChanged: (tags) => setState(() => _themes = tags),
        ),
        const SizedBox(height: 24),
        const GrimoireSectionTitle('Stratégie du joueur'),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('turn-edit-strategy'),
          controller: _strategy,
          decoration: const InputDecoration(
              labelText: 'Intention du joueur', alignLabelWithHint: true),
          minLines: 2,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
        ),
        _TagsEditor(
          name: 'orientation',
          hint: '+ Ajouter une orientation',
          tags: _orientations,
          vocabulary: TurnLabels.orientations,
          onChanged: (tags) => setState(() => _orientations = tags),
        ),
      ];
}

/// Removable tags plus a menu of the [vocabulary] words not used yet.
/// E2E keys: `turn-<name>-<tag>`, `turn-<name>-add`.
class _TagsEditor extends StatelessWidget {
  const _TagsEditor({
    required this.name,
    required this.hint,
    required this.tags,
    required this.vocabulary,
    required this.onChanged,
  });

  final String name;
  final String hint;
  final List<String> tags;
  final List<String> vocabulary;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final available = vocabulary.where((t) => !tags.contains(t)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tag in tags)
              InkTag(
                TurnLabels.word(tag),
                key: ValueKey('turn-$name-$tag'),
                onDeleted: () => onChanged([...tags]..remove(tag)),
              ),
          ],
        ),
        if (available.isNotEmpty)
          DropdownButton<String>(
            key: ValueKey('turn-$name-add'),
            hint: Text(hint),
            value: null,
            items: [
              for (final t in available)
                DropdownMenuItem(value: t, child: Text(TurnLabels.word(t))),
            ],
            onChanged: (tag) {
              if (tag != null) onChanged([...tags, tag]);
            },
          ),
      ],
    );
  }
}
