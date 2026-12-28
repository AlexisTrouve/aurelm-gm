import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/labels/domain_labels.dart';
import '../../../data/database.dart';
import '../../../providers/database_provider.dart';
import '../../../providers/subject_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import '../../entities/widgets/notes_menu_button.dart' show NoteAttachment;
import '../../entities/widgets/notes_section.dart';
import '../subject_wording.dart';

/// Edit mode of the subject sheet: title, status, direction, category,
/// description, source quote, tags.
///
/// WHY its own widget: the draft only lives while editing, so mounting/unmounting
/// this widget IS entering/leaving edit mode (same split as the entity sheet).
/// HOW: everything is written on save; [onClose] is called on cancel and after it.
class SubjectEditForm extends ConsumerStatefulWidget {
  const SubjectEditForm({super.key, required this.subject, required this.onClose});

  final SubjectRow subject;
  final VoidCallback onClose;

  @override
  ConsumerState<SubjectEditForm> createState() => _SubjectEditFormState();
}

class _SubjectEditFormState extends ConsumerState<SubjectEditForm> {
  bool _saving = false;

  late final _title = TextEditingController(text: widget.subject.title);
  late final _description = TextEditingController(text: widget.subject.description);
  late final _quote = TextEditingController(text: widget.subject.sourceQuote);
  late String _status = widget.subject.status;
  late String _direction = widget.subject.direction;
  late String _category = widget.subject.category;
  late final List<String> _tags = [...widget.subject.tagList];

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _quote.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final db = ref.read(databaseProvider);
    if (title.isEmpty || db == null) return;
    setState(() => _saving = true);
    try {
      final description = _description.text.trim();
      await updateSubject(
        ref,
        subjectId: widget.subject.id,
        title: title,
        description: description,
        direction: _direction,
        category: _category,
        status: _status,
        tags: _tags,
        sourceQuote: _quote.text.trim(),
      );
      // Protect what the GM wrote, on top of the locks already set. An emptied
      // field gets no lock: the pipeline may fill it again.
      final locks =
          ref.read(subjectGmFieldsProvider(widget.subject.id)).valueOrNull ?? {};
      await db.subjectDao.updateGmFields(widget.subject.id, {
        ...locks,
        'title',
        if (description.isNotEmpty) 'description',
        if (_tags.isNotEmpty) 'tags',
      });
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
              title: "Modifier l'intrigue",
              leading: SheetAction(
                key: const ValueKey('subject-edit-cancel'),
                icon: Icons.close,
                tooltip: 'Annuler',
                onPressed: widget.onClose,
              ),
              actions: [
                FilledButton(
                  key: const ValueKey('subject-edit-save'),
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
                  children: _fields(),
                ),
              ),
            ),
          ],
        ),
      );

  List<Widget> _fields() => [
        _text('title', _title, 'Titre *', maxLines: 1),
        const SizedBox(height: 16),
        _choice('status', 'Statut', SubjectWording.statuses, _status,
            (v) => _status = v),
        const SizedBox(height: 16),
        _choice('direction', 'Direction', SubjectWording.directions, _direction,
            (v) => _direction = v),
        const SizedBox(height: 16),
        _choice('category', 'Catégorie', SubjectWording.categories, _category,
            (v) => _category = v),
        const SizedBox(height: 16),
        _text('description', _description, 'Description', maxLines: 10),
        const SizedBox(height: 16),
        _text('quote', _quote, 'Extrait du tour (optionnel)',
            maxLines: 6, hint: 'Citation mot pour mot du tour…'),
        const SizedBox(height: 24),
        GrimoireSectionTitle('Tags', trailing: _addTagButton()),
        const SizedBox(height: 8),
        if (_tags.isEmpty)
          Text('Aucun tag',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tag in _tags)
              InkTag(
                DomainLabels.tag(tag),
                key: ValueKey('subject-edit-tag-$tag'),
                onDeleted: () => setState(() => _tags.remove(tag)),
              ),
          ],
        ),
        const SizedBox(height: 24),
        NotesSection(attachment: NoteAttachment.subject, attachmentId: widget.subject.id),
      ];

  Widget _text(String key, TextEditingController controller, String label,
          {required int maxLines, String? hint}) =>
      TextField(
        key: ValueKey('subject-edit-$key'),
        controller: controller,
        decoration: InputDecoration(
            labelText: label, hintText: hint, alignLabelWithHint: true),
        minLines: 1,
        maxLines: maxLines,
        textCapitalization: TextCapitalization.sentences,
      );

  Widget _choice(String key, String label, Map<String, String> wording, String value,
          ValueChanged<String> onPicked) =>
      DropdownButtonFormField<String>(
        key: ValueKey('subject-edit-$key'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final e in wording.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) => setState(() => onPicked(v!)),
      );

  Widget _addTagButton() => PopupMenuButton<String>(
        key: const ValueKey('subject-edit-tag-add'),
        tooltip: 'Ajouter un tag',
        onSelected: (tag) => setState(() => _tags.add(tag)),
        itemBuilder: (_) => [
          for (final tag in SubjectWording.tagVocabulary)
            if (!_tags.contains(tag))
              PopupMenuItem(
                key: ValueKey('subject-tag-option-$tag'),
                value: tag,
                child: Text(DomainLabels.tag(tag)),
              ),
        ],
        // Same footprint and ink as the « + » of the notes below.
        child: SizedBox.square(
          dimension: 36,
          child: Icon(Icons.add,
              size: 19, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}
