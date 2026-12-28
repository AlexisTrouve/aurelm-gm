import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/labels/domain_labels.dart';
import '../../models/subject_with_details.dart';
import '../../providers/database_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/subject_provider.dart';
import '../../widgets/common/error_view.dart';
import '../../widgets/common/gm_lock_menu.dart';
import '../../widgets/common/loading_indicator.dart';
import '../../widgets/common/sheet_host.dart';
import '../../widgets/grimoire/grimoire.dart';
import '../entities/widgets/notes_menu_button.dart' show NoteAttachment;
import '../entities/widgets/notes_section.dart';
import 'subject_wording.dart';
import 'widgets/subject_edit_form.dart';
import 'widgets/subject_option_list.dart';
import 'widgets/subject_quote.dart';
import 'widgets/subject_resolution_list.dart';
import 'widgets/subject_summary.dart';

/// Subject sheet ("intrigue"), the entity sheet's sibling in the shell's 440–640 px
/// parchment panel: header, at-a-glance summary, tags, description, options,
/// resolutions, notes. Editing swaps the whole sheet for a [SubjectEditForm].
class SubjectDetailScreen extends ConsumerStatefulWidget {
  final int subjectId;

  const SubjectDetailScreen({super.key, required this.subjectId});

  @override
  ConsumerState<SubjectDetailScreen> createState() => _SubjectDetailScreenState();
}

class _SubjectDetailScreenState extends ConsumerState<SubjectDetailScreen> {
  bool _editMode = false;

  /// Locking is immediate; it only ever protects data.
  Future<void> _lockField(String field) => _writeLocks((locks) => {...locks, field});

  /// Unlocking asks first: the pipeline may then overwrite the GM's text.
  Future<void> _unlockField(String field) async {
    final confirmed = await _confirm(
      title: 'Déverrouiller ce champ ?',
      message: 'Le pipeline pourra modifier ce champ lors de sa prochaine exécution.',
      action: 'Déverrouiller',
      actionKey: 'gm-unlock-confirm',
    );
    if (confirmed) await _writeLocks((locks) => {...locks}..remove(field));
  }

  Future<void> _writeLocks(Set<String> Function(Set<String>) change) async {
    final db = ref.read(databaseProvider);
    if (db == null) return;
    final current = ref.read(subjectGmFieldsProvider(widget.subjectId)).valueOrNull ?? {};
    await db.subjectDao.updateGmFields(widget.subjectId, change(current));
  }

  Future<void> _closeSubject(String status) async {
    final resolved = status == 'resolved';
    final confirmed = await _confirm(
      title: "Clore l'intrigue ?",
      message: 'Marquer cette intrigue comme ${resolved ? 'résolue' : 'abandonnée'} ?',
      action: resolved ? 'Marquer résolue' : 'Abandonner',
      actionKey: 'subject-close-confirm',
    );
    if (confirmed) await closeSubject(ref, widget.subjectId, status);
  }

  /// False when cancelled, dismissed, or when the sheet went away meanwhile.
  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
    required String actionKey,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            key: const ValueKey('subject-dialog-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: ValueKey(actionKey),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  void _close() => closeSheet(context, fallback: '/subjects');

  @override
  Widget build(BuildContext context) {
    return ref.watch(subjectDetailProvider(widget.subjectId)).when(
          loading: () => const Scaffold(body: LoadingIndicator()),
          error: (e, _) => Scaffold(body: ErrorView(message: e.toString())),
          data: (detail) => SelectionArea(
            child: switch (detail) {
              null => Scaffold(
                  body: Column(
                    children: [
                      SheetHeader(title: 'Intrigue introuvable', leading: _backButton()),
                    ],
                  ),
                ),
              final d when _editMode => SubjectEditForm(
                  subject: d.subject,
                  onClose: () => setState(() => _editMode = false),
                ),
              final d => Scaffold(
                  body: Column(
                    children: [
                      _buildHeader(context, d),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                          child: _buildBody(context, d),
                        ),
                      ),
                    ],
                  ),
                ),
            },
          ),
        );
  }

  Widget _backButton() => SheetAction(
        key: const ValueKey('subject-back'),
        icon: Icons.arrow_back,
        tooltip: 'Fermer la fiche',
        onPressed: _close,
      );

  Widget _buildHeader(BuildContext context, SubjectDetail detail) {
    final s = detail.subject;
    final isFav = ref.watch(favoritesProvider).contains('subject_${s.id}');
    final locked = ref.watch(subjectGmFieldsProvider(s.id)).valueOrNull ?? {};

    return SheetHeader(
      title: s.title,
      emblem: SubjectWording.categoryIcon(s.category),
      leading: _backButton(),
      actions: [
        SheetAction(
          key: const ValueKey('subject-favorite'),
          icon: isFav ? Icons.star : Icons.star_border,
          activeColor: isFav ? Theme.of(context).colorScheme.primary : null,
          tooltip: isFav ? 'Retirer des favoris' : 'Ajouter aux favoris',
          onPressed: () =>
              ref.read(favoritesProvider.notifier).toggle('subject', s.id, s.civId),
        ),
        SheetAction(
          key: const ValueKey('subject-edit'),
          icon: Icons.edit_outlined,
          tooltip: 'Modifier',
          onPressed: () => setState(() => _editMode = true),
        ),
        // A closed subject is reopened through the edit form's status.
        if (s.status == 'open') _CloseMenu(onSelected: _closeSubject),
        GmLockMenu(
          locked: locked,
          onLock: _lockField,
          onUnlock: _unlockField,
          fields: [
            const GmLockField('title', 'Titre'),
            const GmLockField('direction', 'Direction'),
            const GmLockField('category', 'Catégorie'),
            const GmLockField('status', 'Statut'),
            GmLockField('tags', 'Tags', empty: s.tagList.isEmpty),
            GmLockField('description', 'Description', empty: s.description?.isEmpty ?? true),
            GmLockField('source_quote', 'Extrait du tour',
                empty: s.sourceQuote?.isEmpty ?? true),
          ],
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, SubjectDetail detail) {
    final s = detail.subject;
    final tags = s.tagList;
    final attempts = detail.resolutionCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SubjectSummary(detail: detail),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final t in tags) InkTag(DomainLabels.tag(t))],
          ),
        ],
        if (s.description?.isNotEmpty ?? false) ...[
          const SizedBox(height: 14),
          Text(s.description!, style: const TextStyle(fontSize: 15, height: 1.55)),
        ],
        if (s.sourceQuote?.isNotEmpty ?? false) ...[
          const SizedBox(height: 8),
          SubjectQuote(s.sourceQuote!,
              key: const ValueKey('subject-quote'), initiallyOpen: true),
        ],
        if (detail.options.isNotEmpty) ...[
          const SizedBox(height: 20),
          const GrimoireSectionTitle('Options proposées'),
          SubjectOptionList(detail: detail),
        ],
        const SizedBox(height: 20),
        GrimoireSectionTitle(
          detail.isResolved ? 'Résolutions' : 'Tentatives de résolution',
          // Beside the title, not in it: the serif's old-style "1" reads as "ı".
          trailing: attempts == 0
              ? null
              : Text('$attempts',
                  key: const ValueKey('resolution-count'),
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
        SubjectResolutionList(detail: detail),
        const SizedBox(height: 16),
        OrnateDivider(color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 4),
        NotesSection(attachment: NoteAttachment.subject, attachmentId: s.id),
      ],
    );
  }
}

/// Toolbar menu closing an open subject. Same footprint as a [SheetAction].
class _CloseMenu extends StatelessWidget {
  const _CloseMenu({required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        key: const ValueKey('subject-close'),
        tooltip: "Clore l'intrigue",
        onSelected: onSelected,
        itemBuilder: (_) => [
          _item('resolved', Icons.check_circle_outline, 'Marquer comme résolue'),
          _item('abandoned', Icons.cancel_outlined, 'Abandonner'),
        ],
        child: SizedBox.square(
          dimension: 36,
          child: Icon(Icons.check_circle_outline,
              size: 19, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );

  PopupMenuItem<String> _item(String status, IconData icon, String label) =>
      PopupMenuItem(
        key: ValueKey('subject-close-$status'),
        value: status,
        height: 40,
        child: Row(
          children: [
            Icon(icon, size: 18, color: SubjectWording.tone(status).wax),
            const SizedBox(width: 10),
            Text(label),
          ],
        ),
      );
}
