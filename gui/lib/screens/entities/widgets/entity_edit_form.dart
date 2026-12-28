import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/labels/domain_labels.dart';
import '../../../data/database.dart'; // AliasRow
import '../../../data/daos/relation_dao.dart'; // RelationWithNames
import '../../../models/entity_with_details.dart';
import '../../../providers/civilization_provider.dart';
import '../../../providers/database_provider.dart';
import '../../../providers/entity_provider.dart';
import '../../../widgets/common/move_to_trash.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'mention_timeline.dart';
import 'notes_menu_button.dart' show NoteAttachment;
import 'notes_section.dart';

/// Edit mode of the entity sheet: name, type, civ, description, tags, aliases,
/// relations.
///
/// WHY its own widget: the draft (controllers, tag copy, lock snapshot) only
/// lives while editing, so mounting/unmounting this widget IS entering/leaving
/// edit mode — the read view carries none of that state.
/// HOW: basic fields and tags are written on save; aliases and relations are
/// written immediately. [onClose] is called on cancel and after a save.
class EntityEditForm extends ConsumerStatefulWidget {
  final EntityWithDetails entity;
  final VoidCallback onClose;

  const EntityEditForm({super.key, required this.entity, required this.onClose});

  @override
  ConsumerState<EntityEditForm> createState() => _EntityEditFormState();
}

class _EntityEditFormState extends ConsumerState<EntityEditForm> {
  bool _saving = false;

  // GM-locked fields when editing started — preserved and extended on save.
  Set<String> _gmFields = {};

  // Basic fields
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String? _selectedType;
  int? _selectedCivId;

  // Tags (mutable copy of JSON array)
  List<String> _editTags = [];

  // Add-alias inline
  final _aliasCtrl = TextEditingController();

  // Add-relation inline
  bool _showAddRelation = false;
  String? _newRelType;
  int? _newRelTargetId;
  final _newRelDescCtrl = TextEditingController();
  final _relSearchCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _aliasCtrl.dispose();
    _newRelDescCtrl.dispose();
    _relSearchCtrl.dispose();
    super.dispose();
  }

  int get _entityId => widget.entity.entity.id;

  @override
  void initState() {
    super.initState();
    final row = widget.entity.entity;
    _nameCtrl.text = row.canonicalName;
    _descCtrl.text = row.description ?? '';
    _selectedType = row.entityType;
    _selectedCivId = row.civId;
    _editTags = widget.entity.tags;
    _gmFields = Set<String>.from(
      ref.read(entityGmFieldsProvider(_entityId)).valueOrNull ?? {},
    );
  }

  Future<void> _save() async {
    final db = ref.read(databaseProvider);
    if (db == null) return;
    setState(() => _saving = true);
    try {
      await db.entityDao.updateEntity(
        entityId: _entityId,
        canonicalName: _nameCtrl.text.trim(),
        entityType: _selectedType!,
        civId: _selectedCivId,
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      );
      await db.entityDao.updateEntityTags(_entityId, _editTags);

      // Auto-lock fields that now have GM content — preserves existing locks.
      // Empty fields are not locked: if GM clears a field, pipeline can re-fill it.
      final locked = Set<String>.from(_gmFields);
      if (_descCtrl.text.trim().isNotEmpty) locked.add('description');
      if (_editTags.isNotEmpty) locked.add('tags');
      await db.entityDao.updateGmFields(_entityId, locked);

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
              title: "Modifier l'entité",
              leading: SheetAction(
                key: const ValueKey('entity-edit-cancel'),
                icon: Icons.close,
                tooltip: 'Annuler',
                onPressed: widget.onClose,
              ),
              actions: [
                FilledButton(
                  key: const ValueKey('entity-edit-save'),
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
                  children: _buildBody(context),
                ),
              ),
            ),
          ],
        ),
      );

  List<Widget> _buildBody(BuildContext context) {
    final civsAsync = ref.watch(civListProvider);
    return [
      // Nom canonique
      TextFormField(
        key: const ValueKey('entity-edit-name'),
        controller: _nameCtrl,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Nom canonique *'),
      ),
      const SizedBox(height: 16),

      // Type
      DropdownButtonFormField<String>(
        value: _selectedType,
        isExpanded: true, // long labels ellipsize instead of overflowing
        decoration: const InputDecoration(labelText: 'Type *'),
        items: AppConstants.entityTypes
            .map((t) => DropdownMenuItem(value: t, child: Text(DomainLabels.entityType(t))))
            .toList(),
        onChanged: (v) => setState(() => _selectedType = v),
      ),
      const SizedBox(height: 16),

      // Civilisation
      civsAsync.when(
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const SizedBox.shrink(),
        data: (civs) => DropdownButtonFormField<int?>(
          value: _selectedCivId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Civilisation'),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Aucune')),
            ...civs.map((c) => DropdownMenuItem(
                  value: c.civ.id,
                  child: Text(c.civ.name),
                )),
          ],
          onChanged: (v) => setState(() => _selectedCivId = v),
        ),
      ),
      const SizedBox(height: 16),

      // Description
      TextFormField(
        key: const ValueKey('entity-edit-description'),
        controller: _descCtrl,
        decoration: const InputDecoration(
          labelText: 'Description',
          alignLabelWithHint: true,
        ),
        maxLines: 10,
        minLines: 2,
      ),
      const SizedBox(height: 24),

      // Tags
      const GrimoireSectionTitle('Tags'),
      const SizedBox(height: 8),
      _buildTagsEdit(context),
      const SizedBox(height: 24),

      // Aliases
      const GrimoireSectionTitle('Autres noms'),
      _buildAliasesEdit(context),
      const SizedBox(height: 24),

      // Relations
      const GrimoireSectionTitle('Relations'),
      _buildRelationsEdit(context),
      const SizedBox(height: 24),

      // Mentions (read-only)
      const GrimoireSectionTitle('Mentions par tour'),
      MentionTimeline(entityId: _entityId, total: widget.entity.mentionCount),
      const SizedBox(height: 24),
      NotesSection(attachment: NoteAttachment.entity, attachmentId: _entityId),
    ];
  }

  Widget _buildTagsEdit(BuildContext context) {
    final allTagsAsync = ref.watch(entityTagsProvider);
    const vocab = [
      'militaire', 'religieux', 'politique', 'economique', 'culturel',
      'diplomatique', 'technologique', 'mythologique', 'actif', 'disparu',
      'emergent', 'legendaire',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tag in _editTags)
              InkTag(
                DomainLabels.tag(tag),
                onDeleted: () => setState(() => _editTags.remove(tag)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        allTagsAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
          data: (dbTags) {
            final available = {...dbTags, ...vocab}
                .where((t) => !_editTags.contains(t))
                .toList()..sort();
            if (available.isEmpty) return const SizedBox.shrink();
            return DropdownButton<String>(
              hint: const Text('+ Ajouter un tag'),
              value: null,
              items: available
                  .map((t) => DropdownMenuItem(value: t, child: Text(DomainLabels.tag(t))))
                  .toList(),
              onChanged: (tag) {
                if (tag != null) setState(() => _editTags.add(tag));
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildAliasesEdit(BuildContext context) {
    final db = ref.watch(databaseProvider);
    if (db == null) return const SizedBox.shrink();
    return StreamBuilder<List<AliasRow>>(
      stream: db.entityDao.watchAliasesForEntity(_entityId),
      builder: (context, snapshot) {
        final aliases = snapshot.data ?? [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Existing aliases — each with delete button
            ...aliases.map((a) => Row(
                  children: [
                    const Icon(Icons.label_outline, size: 16),
                    const SizedBox(width: 8),
                    Expanded(child: Text(a.alias)),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      tooltip: 'Supprimer ce nom',
                      color: Theme.of(context).colorScheme.error,
                      onPressed: () async {
                        await moveToTrash(context, table: 'entity_aliases', id: a.id);
                      },
                    ),
                  ],
                )),
            // Add alias row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _aliasCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Nouveau nom…',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addAlias(db),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: 'Ajouter',
                  onPressed: () => _addAlias(db),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _addAlias(dynamic db) async {
    final text = _aliasCtrl.text.trim();
    if (text.isEmpty) return;
    await db.entityDao.addAlias(_entityId, text);
    _aliasCtrl.clear();
  }
  Widget _buildRelationsEdit(BuildContext context) {
    final db = ref.watch(databaseProvider);
    if (db == null) return const SizedBox.shrink();
    return StreamBuilder<List<RelationWithNames>>(
      stream: db.relationDao.watchRelationsWithNamesForEntity(_entityId),
      builder: (context, snapshot) {
        final relations = snapshot.data ?? [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Existing relations — each with delete button
            ...relations.map((r) => Row(
                  children: [
                    Icon(r.isOutgoing ? Icons.arrow_forward : Icons.arrow_back,
                        size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${r.relatedName} · '
                        '${DomainLabels.relationRole(r.relation.relationType, outgoing: r.isOutgoing)}',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      tooltip: 'Supprimer',
                      color: Theme.of(context).colorScheme.error,
                      onPressed: () async {
                        await db.relationDao.removeRelation(r.relation.id);
                      },
                    ),
                  ],
                )),
            // Add relation toggle
            if (!_showAddRelation)
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Ajouter une relation'),
                onPressed: () => setState(() {
                  _showAddRelation = true;
                  _newRelType = AppConstants.relationTypes.first;
                  _newRelTargetId = null;
                  // reset target
                  _newRelDescCtrl.clear();
                  _relSearchCtrl.clear();
                }),
              )
            else
              _buildAddRelationForm(context, db),
          ],
        );
      },
    );
  }

  Widget _buildAddRelationForm(BuildContext context, dynamic db) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Entity search autocomplete
            Autocomplete<EntityWithDetails>(
              fieldViewBuilder:
                  (context, ctrl, focusNode, onSubmit) => TextField(
                controller: ctrl,
                focusNode: focusNode,
                decoration: const InputDecoration(
                  labelText: 'Entité cible *',
                  isDense: true,
                ),
              ),
              optionsBuilder: (value) async {
                if (value.text.length < 2) return [];
                return db.entityDao.searchEntities(value.text);
              },
              displayStringForOption: (e) => e.entity.canonicalName,
              onSelected: (e) => setState(() {
                _newRelTargetId = e.entity.id;
              }),
            ),
            const SizedBox(height: 8),
            // Relation type dropdown
            DropdownButtonFormField<String>(
              value: _newRelType,
              isExpanded: true,
              decoration: const InputDecoration(
                  labelText: 'Rôle de la cible *', isDense: true),
              items: AppConstants.relationTypes
                  .map((t) => DropdownMenuItem(
                      value: t,
                      child: Text(DomainLabels.relationRole(t, outgoing: true))))
                  .toList(),
              onChanged: (v) => setState(() => _newRelType = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _newRelDescCtrl,
              decoration: const InputDecoration(
                  labelText: 'Description (optionnel)', isDense: true),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => setState(() => _showAddRelation = false),
                  child: const Text('Annuler'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _newRelTargetId == null
                      ? null
                      : () async {
                          await db.relationDao.addRelation(
                            sourceEntityId: _entityId,
                            targetEntityId: _newRelTargetId!,
                            relationType: _newRelType!,
                            description: _newRelDescCtrl.text.trim().isEmpty
                                ? null
                                : _newRelDescCtrl.text.trim(),
                          );
                          setState(() => _showAddRelation = false);
                        },
                  child: const Text('Ajouter'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
