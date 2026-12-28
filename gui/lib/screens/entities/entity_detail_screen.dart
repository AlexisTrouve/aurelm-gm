import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/labels/domain_labels.dart';
import '../../models/entity_with_details.dart';
import '../../providers/database_provider.dart';
import '../../providers/entity_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../widgets/common/entity_type_icon.dart';
import '../../widgets/common/error_view.dart';
import '../../widgets/common/gm_lock_menu.dart';
import '../../widgets/common/loading_indicator.dart';
import '../../widgets/common/sheet_host.dart';
import '../../widgets/grimoire/grimoire.dart';
import 'widgets/entity_edit_form.dart';
import 'widgets/mention_timeline.dart';
import 'widgets/naming_history.dart';
import 'widgets/notes_menu_button.dart' show NoteAttachment;
import 'widgets/notes_section.dart';
import 'widgets/relation_list.dart';

/// Entity sheet, laid out for the shell's 440–640 px parchment panel: header with
/// the engraved name, then type/tags, description, names, relations, mentions,
/// notes. Editing swaps the whole sheet for an [EntityEditForm].
class EntityDetailScreen extends ConsumerStatefulWidget {
  final int entityId;
  const EntityDetailScreen({super.key, required this.entityId});

  @override
  ConsumerState<EntityDetailScreen> createState() => _EntityDetailScreenState();
}

class _EntityDetailScreenState extends ConsumerState<EntityDetailScreen> {
  bool _editMode = false;

  /// Add [field] to gm_fields immediately — no confirmation needed to lock.
  Future<void> _lockField(String field) async {
    final db = ref.read(databaseProvider);
    if (db == null) return;
    final current = ref.read(entityGmFieldsProvider(widget.entityId)).valueOrNull ?? {};
    await db.entityDao.updateGmFields(widget.entityId, {...current, field});
  }

  /// Remove a single field from GM locks after user confirmation.
  Future<void> _unlockField(String field) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Déverrouiller ce champ ?'),
        content: const Text(
          'Le pipeline pourra modifier ce champ lors de sa prochaine exécution.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const ValueKey('gm-unlock-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Déverrouiller'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final db = ref.read(databaseProvider);
    if (db == null) return;
    final current = ref.read(entityGmFieldsProvider(widget.entityId)).valueOrNull ?? {};
    await db.entityDao.updateGmFields(widget.entityId, {...current}..remove(field));
  }

  Future<void> _toggleHidden(bool currentlyHidden) async {
    await ref
        .read(databaseProvider)
        ?.entityDao
        .setEntityHidden(widget.entityId, hidden: !currentlyHidden);
  }

  /// Re-enabling is immediate; disabling asks first, then leaves the sheet.
  Future<void> _toggleDisabled(bool currentlyDisabled) async {
    final db = ref.read(databaseProvider);
    if (db == null) return;
    if (currentlyDisabled) {
      await db.entityDao.setEntityDisabled(widget.entityId, disabled: false);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Désactiver cette entité ?'),
        content: const Text(
          "L'entité sera retirée de toutes les vues.\n"
          'Vous pourrez la réactiver depuis la vue « Désactivées ».',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const ValueKey('entity-disable-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Désactiver'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await db.entityDao.setEntityDisabled(widget.entityId, disabled: true);
    if (mounted) _close();
  }

  void _close() => closeSheet(context, fallback: '/entities');

  void _leaveEditMode() {
    // The naming history is a one-shot query: re-read it, aliases may have changed.
    ref.invalidate(namingHistoryProvider(widget.entityId));
    setState(() => _editMode = false);
  }

  @override
  Widget build(BuildContext context) {
    final entityAsync = ref.watch(entityDetailProvider(widget.entityId));

    return entityAsync.when(
      loading: () => const Scaffold(body: LoadingIndicator()),
      error: (e, _) => Scaffold(body: ErrorView(message: e.toString())),
      data: (entity) => SelectionArea(
        child: switch (entity) {
          null => Scaffold(
              body: Column(
                children: [
                  SheetHeader(title: 'Entité introuvable', leading: _backButton()),
                ],
              ),
            ),
          final e when _editMode => EntityEditForm(entity: e, onClose: _leaveEditMode),
          final e => Scaffold(
              body: Column(
                children: [
                  _buildHeader(context, e),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                      child: _buildBody(context, e),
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
        key: const ValueKey('entity-back'),
        icon: Icons.arrow_back,
        tooltip: 'Fermer la fiche',
        onPressed: _close,
      );

  Widget _buildHeader(BuildContext context, EntityWithDetails details) {
    final scheme = Theme.of(context).colorScheme;
    final entity = details.entity;
    final isFav = ref.watch(favoritesProvider).contains('entity_${widget.entityId}');
    final locked = ref.watch(entityGmFieldsProvider(widget.entityId)).valueOrNull ?? {};

    return SheetHeader(
      title: entity.canonicalName,
      emblem: EntityTypeIcon.iconFor(entity.entityType),
      leading: _backButton(),
      actions: [
        SheetAction(
          key: const ValueKey('entity-favorite'),
          icon: isFav ? Icons.star : Icons.star_border,
          activeColor: isFav ? scheme.primary : null,
          tooltip: isFav ? 'Retirer des favoris' : 'Ajouter aux favoris',
          onPressed: () => ref
              .read(favoritesProvider.notifier)
              .toggle('entity', widget.entityId, entity.civId),
        ),
        SheetAction(
          key: const ValueKey('entity-edit'),
          icon: Icons.edit_outlined,
          tooltip: 'Modifier',
          onPressed: () => setState(() => _editMode = true),
        ),
        SheetAction(
          key: const ValueKey('entity-graph'),
          icon: Icons.hub_outlined,
          tooltip: 'Voir dans le graphe',
          onPressed: () => context.go('/graph', extra: {'entityId': widget.entityId}),
        ),
        GmLockMenu(
          locked: locked,
          onLock: _lockField,
          onUnlock: _unlockField,
          fields: [
            const GmLockField('canonical_name', 'Nom'),
            const GmLockField('entity_type', 'Type'),
            GmLockField('tags', 'Tags', empty: details.tags.isEmpty),
            GmLockField('description', 'Description', empty: entity.description == null),
          ],
        ),
        SheetAction(
          key: const ValueKey('entity-hide'),
          icon: entity.hidden ? Icons.visibility : Icons.visibility_off_outlined,
          activeColor: entity.hidden ? scheme.primary : null,
          tooltip: entity.hidden
              ? 'Afficher (retirer du masquage)'
              : 'Masquer de la vue principale',
          onPressed: () => _toggleHidden(entity.hidden),
        ),
        SheetAction(
          key: const ValueKey('entity-disable'),
          icon: Icons.block,
          activeColor: entity.disabled ? scheme.error : null,
          tooltip: entity.disabled
              ? 'Réactiver cette entité'
              : 'Désactiver cette entité (retrait complet)',
          onPressed: () => _toggleDisabled(entity.disabled),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, EntityWithDetails details) {
    final scheme = Theme.of(context).colorScheme;
    final entity = details.entity;
    final count = details.mentionCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${DomainLabels.entityType(entity.entityType)}  ·  '
              '${count == 0 ? 'aucune mention' : '$count mention${count > 1 ? 's' : ''}'}',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (entity.isActive == 0) const StatusSeal(label: 'Inactive'),
            if (entity.hidden) const StatusSeal(label: 'Masquée', tone: SealTone.info),
            if (entity.disabled)
              const StatusSeal(label: 'Désactivée', tone: SealTone.danger),
          ],
        ),
        if (details.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final t in details.tags) InkTag(DomainLabels.tag(t))],
          ),
        ],
        if (entity.description != null) ...[
          const SizedBox(height: 14),
          Text(entity.description!, style: const TextStyle(fontSize: 15, height: 1.55)),
        ],
        // Carries its own title and top gap: absent when there is one name only.
        NamingHistory(entityId: widget.entityId),
        const SizedBox(height: 20),
        const GrimoireSectionTitle('Relations'),
        RelationList(entityId: widget.entityId),
        const SizedBox(height: 20),
        const GrimoireSectionTitle('Mentions par tour'),
        MentionTimeline(entityId: widget.entityId, total: count),
        const SizedBox(height: 16),
        OrnateDivider(color: scheme.primary),
        const SizedBox(height: 4),
        NotesSection(attachment: NoteAttachment.entity, attachmentId: widget.entityId),
      ],
    );
  }
}
