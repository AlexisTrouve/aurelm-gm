import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/database.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'notes_menu_button.dart';

/// GM notes as a section of the sheet, for any [NoteAttachment].
///
/// WHY: the side rail took a fifth of a 440 px panel and cut titles to six letters.
/// HOW: rows open the same floating windows as the rail (read, edit, pin, delete).
/// E2E keys: `note-add`, `note-<id>`.
class NotesSection extends ConsumerWidget {
  const NotesSection({super.key, required this.attachment, required this.attachmentId});

  final NoteAttachment attachment;
  final int attachmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = watchNotesOf(ref, attachment, attachmentId).valueOrNull ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrimoireSectionTitle(
          'Notes',
          trailing: SheetAction(
            key: const ValueKey('note-add'),
            icon: Icons.add,
            tooltip: 'Nouvelle note',
            onPressed: () => showNoteAddWindow(context, attachment, attachmentId),
          ),
        ),
        if (notes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('Aucune note',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        for (final note in notes) _NoteRow(key: ValueKey('note-${note.id}'), note: note),
      ],
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({super.key, required this.note});

  final NoteRow note;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pinned = note.pinned == 1;
    return InkWell(
      onTap: () => showNoteViewWindow(context, note),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 10),
              child: Icon(
                pinned ? Icons.star : Icons.history_edu,
                size: 16,
                color: pinned ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (note.title.isNotEmpty)
                    Text(
                      note.title,
                      style: const TextStyle(
                        fontFamily: GrimoireFonts.serif,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                        height: 1.2,
                        fontFeatures: GrimoireFonts.liningFigures,
                      ),
                    ),
                  if (note.content.isNotEmpty)
                    Text(
                      note.content,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.5),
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
