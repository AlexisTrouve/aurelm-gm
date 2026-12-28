import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/daos/entity_dao.dart';
import '../../../providers/entity_provider.dart';
import '../../../widgets/common/show_more_list.dart';
import '../../../widgets/grimoire/grimoire.dart';

/// The mentions of an entity grouped by turn: turn lozenge, turn title, then one
/// excerpt per mention.
///
/// Tapping an excerpt opens the turn with that mention's exact wording highlighted;
/// the lozenge does the same with the turn's first mention.
/// [total] is the entity's real mention count: the query only returns the latest
/// ones, and the sheet must say so rather than pass a part off as the whole.
/// E2E keys: `mention-turn-<turn id>`, `mention-<mention id>`.
class MentionTimeline extends ConsumerWidget {
  final int entityId;
  final int total;

  const MentionTimeline({super.key, required this.entityId, required this.total});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return ref.watch(entityMentionsProvider(entityId)).when(
          loading: () => const SizedBox(height: 24),
          error: (_, __) => Text('Mentions illisibles', style: muted),
          data: (mentions) {
            if (mentions.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('Aucune mention', style: muted),
              );
            }
            final byTurn = <int, List<MentionWithContext>>{};
            for (final m in mentions) {
              byTurn.putIfAbsent(m.mention.turnId, () => []).add(m);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShowMoreList(
                  initial: 5,
                  moreLabel: (n) => 'Voir les $n autres tours',
                  children: [for (final group in byTurn.values) _TurnMentions(group)],
                ),
                if (total > mentions.length)
                  Text('Les ${mentions.length} mentions les plus récentes sur $total.',
                      style: muted.copyWith(fontSize: 12)),
              ],
            );
          },
        );
  }
}

/// One turn's mentions (never empty).
class _TurnMentions extends StatelessWidget {
  final List<MentionWithContext> mentions;

  const _TurnMentions(this.mentions);

  void _openTurn(BuildContext context, MentionWithContext m) => context.push(
        '/turns/${m.mention.turnId}',
        extra: {'highlight': m.mention.mentionText},
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = mentions.first;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed column so the titles line up whatever the number's width.
          SizedBox(
            width: 62,
            child: Align(
              alignment: Alignment.topLeft,
              child: TurnChip(
                key: ValueKey('mention-turn-${first.mention.turnId}'),
                turnNumber: first.turnNumber,
                onTap: () => _openTurn(context, first),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // An untitled turn is headed by its civ: "Tour 18" would only
                // repeat the lozenge.
                Text(
                  first.turnTitle ?? first.civName,
                  style: const TextStyle(
                    fontFamily: GrimoireFonts.serif,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                    height: 1.25,
                    fontFeatures: GrimoireFonts.liningFigures,
                  ),
                ),
                // Several civs share turn numbers: say whose turn this is.
                if (first.turnTitle != null)
                  Text(first.civName,
                      style: TextStyle(fontSize: 11.5, color: scheme.primary)),
                for (final m in mentions)
                  InkWell(
                    key: ValueKey('mention-${m.mention.id}'),
                    onTap: () => _openTurn(context, m),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        m.mention.context ?? '« ${m.mention.mentionText} »',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: GrimoireFonts.serif,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          height: 1.25,
                          fontFeatures: GrimoireFonts.liningFigures,
                          fontStyle: FontStyle.italic,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
