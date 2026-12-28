import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../providers/chat_sessions_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'civ_sheet_parts.dart';

/// The latest conversations with the agent tagged with this civilization. They live
/// behind the bot: when it is offline the list is simply empty.
///
/// E2E keys: `civ-sessions-all`, `civ-session-<session id>`.
class CivSessionsSection extends ConsumerWidget {
  const CivSessionsSection({super.key, required this.civName});

  final String civName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(civSessionsProvider(civName));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrimoireSectionTitle(
          'Discussions',
          // Only with something to see: the sessions screen filters on existing tags
          // and fails on one that no conversation carries.
          trailing: (sessions.valueOrNull ?? []).isEmpty
              ? null
              : SeeAllButton(
                  key: const ValueKey('civ-sessions-all'),
                  onPressed: () {
                    ref.read(sessionsFilterProvider.notifier).state =
                        SessionsFilterState(selectedTag: civName);
                    context.go('/chat/sessions');
                  },
                ),
        ),
        CivAsyncList(
          value: sessions,
          empty: 'Aucune discussion sur cette civilisation',
          error: 'Discussions illisibles',
          builder: (sessions) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in sessions)
                CivSheetRow(
                  key: ValueKey('civ-session-${s.sessionId}'),
                  title: s.name,
                  leading: const RowMedallion(Icons.chat_bubble_outline),
                  lines: [
                    MutedText(s.lastMessage ?? countOf(s.messageCount, 'message'),
                        maxLines: 1),
                  ],
                  onTap: () => context.go('/chat', extra: s.sessionId),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
