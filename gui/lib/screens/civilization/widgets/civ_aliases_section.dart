import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/civ_alias_repository.dart';
import '../../../providers/civ_alias_provider.dart';
import '../../../providers/database_provider.dart';
import '../../../widgets/common/gm_lock_toggle.dart';
import '../../../widgets/common/move_to_trash.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'civ_sheet_parts.dart';

/// "Autres noms": the names under which players and GM also call this civilization.
/// The pipeline reads them to recognise it, hence a GM lock on each one.
///
/// E2E keys: `civ-alias-add`, `civ-alias-field`, `civ-alias-save`,
/// `civ-alias-cancel`, `civ-alias-<id>`, `civ-alias-lock-<id>`.
class CivAliasesSection extends ConsumerStatefulWidget {
  const CivAliasesSection({super.key, required this.civId});

  final int civId;

  @override
  ConsumerState<CivAliasesSection> createState() => _CivAliasesSectionState();
}

class _CivAliasesSectionState extends ConsumerState<CivAliasesSection> {
  final _controller = TextEditingController();
  StreamSubscription<void>? _dbUpdates;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    // The aliases are a one-shot query: without this, undoing a deletion from the
    // snackbar would restore the name in the DB but not on the sheet.
    _dbUpdates = ref.read(databaseProvider)?.tableUpdates().listen((_) => _reload());
  }

  @override
  void dispose() {
    _dbUpdates?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _reload() => ref.invalidate(civAliasesProvider(widget.civId));

  void _closeForm() => setState(() {
        _adding = false;
        _controller.clear();
      });

  Future<void> _add() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    await ref.read(civAliasRepositoryProvider)?.addAlias(widget.civId, name);
    if (!mounted) return;
    _closeForm();
    _reload();
  }

  Future<void> _setLock(CivAliasEntry alias, bool locked) async {
    await ref.read(civAliasRepositoryProvider)?.setGmLock(alias.id, locked: locked);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GrimoireSectionTitle(
            'Autres noms',
            trailing: SheetAction(
              key: const ValueKey('civ-alias-add'),
              icon: Icons.add,
              tooltip: 'Ajouter un autre nom',
              onPressed: () => setState(() => _adding = !_adding),
            ),
          ),
          if (_adding) _form(),
          const SizedBox(height: 6),
          CivAsyncList(
            value: ref.watch(civAliasesProvider(widget.civId)),
            empty: 'Aucun autre nom',
            error: 'Noms illisibles',
            builder: (aliases) => Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [for (final a in aliases) _alias(a)],
            ),
          ),
        ],
      );

  Widget _alias(CivAliasEntry a) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GmLockToggle(
            key: ValueKey('civ-alias-lock-${a.id}'),
            locked: a.gmLock,
            fieldLabel: a.aliasName,
            onLock: () => _setLock(a, true),
            onUnlock: () => _setLock(a, false),
          ),
          Flexible(
            child: InkTag(
              a.aliasName,
              key: ValueKey('civ-alias-${a.id}'),
              onDeleted: () => moveToTrash(context, table: 'civ_aliases', id: a.id),
            ),
          ),
        ],
      );

  Widget _form() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('civ-alias-field'),
                controller: _controller,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Autre nom', isDense: true),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const ValueKey('civ-alias-cancel'),
              onPressed: _closeForm,
              child: const Text('Annuler'),
            ),
            FilledButton(
              key: const ValueKey('civ-alias-save'),
              onPressed: _add,
              child: const Text('Ajouter'),
            ),
          ],
        ),
      );
}
