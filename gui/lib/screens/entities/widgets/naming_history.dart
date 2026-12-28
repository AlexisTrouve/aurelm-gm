import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../providers/entity_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';

/// "Historique des noms": the successive names of an entity as turn lozenges,
/// "T3 : Vieux-Gué → T7 : Gué-Neuf → Mirelune", the current name filled with gold.
///
/// Tapping a name opens the turn where it first appeared, the name highlighted.
/// The section hides itself (title included) when the entity never changed name.
/// The current name carries no turn: the DB records when aliases appeared, not
/// when the canonical name was adopted.
class NamingHistory extends ConsumerWidget {
  final int entityId;

  const NamingHistory({super.key, required this.entityId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(namingHistoryProvider(entityId)).valueOrNull ?? [];
    if (history.length <= 1) return const SizedBox.shrink();

    // Undated aliases sort after the canonical name in the query result; the
    // chain must still end on the current one.
    final chain = [
      ...history.where((e) => !e.isCurrent),
      ...history.where((e) => e.isCurrent),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GrimoireSectionTitle('Historique des noms'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, entry) in chain.indexed)
                // The arrow wraps with the name it leads to, never alone.
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(Icons.arrow_right_alt,
                            size: 18, color: Theme.of(context).colorScheme.primary),
                      ),
                    Flexible(
                      child: TurnChip(
                        key: ValueKey('naming-$i'),
                        turnNumber: entry.turnNumber,
                        label: entry.name,
                        selected: entry.isCurrent,
                        onTap: entry.turnId == null
                            ? null
                            : () => context.push('/turns/${entry.turnId}',
                                extra: {'highlight': entry.name}),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
