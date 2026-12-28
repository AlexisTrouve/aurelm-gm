import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database.dart';
import '../../../providers/database_provider.dart';
import '../../../providers/turn_provider.dart';
import '../../../widgets/common/gm_lock_menu.dart';
import 'turn_fields.dart';

/// The GM locks of a turn: which fields can be protected from the pipeline, and
/// writing them. Locking is immediate, unlocking asks first.
/// E2E keys: those of [GmLockMenu], plus `gm-unlock-confirm`.
class TurnLockMenu extends ConsumerWidget {
  const TurnLockMenu({super.key, required this.turn});

  final TurnRow turn;

  Future<void> _lock(WidgetRef ref, String field) async {
    // Start from the stored locks, never from a copy: a stale one drops the others.
    final current = ref.read(turnGmFieldsProvider(turn.id)).valueOrNull ?? {};
    await ref
        .read(databaseProvider)
        ?.turnDao
        .updateGmFields(turn.id, {...current, field});
  }

  Future<void> _unlock(BuildContext context, WidgetRef ref, String field) async {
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
    if (confirmed != true || !context.mounted) return;
    final current = ref.read(turnGmFieldsProvider(turn.id)).valueOrNull ?? {};
    await ref
        .read(databaseProvider)
        ?.turnDao
        .updateGmFields(turn.id, {...current}..remove(field));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bool blank(String? s) => s == null || s.isEmpty;
    return GmLockMenu(
      locked: ref.watch(turnGmFieldsProvider(turn.id)).valueOrNull ?? {},
      onLock: (field) => _lock(ref, field),
      onUnlock: (field) => _unlock(context, ref, field),
      fields: [
        GmLockField('summary', 'Résumé', empty: blank(turn.summary)),
        GmLockField('game_date_start', 'Début de période', empty: blank(turn.gameDateStart)),
        GmLockField('game_date_end', 'Fin de période', empty: blank(turn.gameDateEnd)),
        GmLockField('thematic_tags', 'Thèmes', empty: turn.themes.isEmpty),
        GmLockField('tech_era', 'Époque', empty: blank(turn.techEra)),
        GmLockField('fantasy_level', 'Surnaturel', empty: blank(turn.fantasyLevel)),
        GmLockField('novelty_summary', 'Nouveautés', empty: blank(turn.noveltySummary)),
        GmLockField('player_strategy', 'Stratégie du joueur',
            empty: blank(turn.playerStrategy)),
        GmLockField('strategy_tags', 'Orientations', empty: turn.orientations.isEmpty),
      ],
    );
  }
}
