import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/chat_provider.dart';
import '../../../providers/chat_sessions_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import '../../civilization/widgets/civ_sheet_parts.dart';
import '../chat_wording.dart';
import 'chat_header.dart';
import 'session_actions.dart';

/// The discussions, over the conversation: switch, start, rename, tag, archive…
/// without leaving it. Shows the same filtered list as the discussions screen.
///
/// E2E keys: `drawer-new`, `drawer-session-<id>`; see also [SessionMenu].
class ChatDrawer extends ConsumerWidget {
  const ChatDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Drawer(
        width: 340,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GrimoireSectionTitle(
                'Discussions',
                trailing: FilledButton.icon(
                  key: const ValueKey('drawer-new'),
                  onPressed: () {
                    startNewSession(ref);
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nouvelle'),
                ),
              ),
              Expanded(
                child: ref.watch(filteredSessionsProvider).when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (_, __) =>
                          const Center(child: MutedText('Discussions illisibles')),
                      data: (sessions) => sessions.isEmpty
                          ? const Center(child: MutedText('Aucune discussion'))
                          : ListView.builder(
                              itemCount: sessions.length,
                              itemBuilder: (_, i) => _DrawerSession(sessions[i]),
                            ),
                    ),
              ),
            ],
          ),
        ),
      );
}

class _DrawerSession extends ConsumerWidget {
  const _DrawerSession(this.session);

  final ChatSessionPreview session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(chatProvider.select((c) => c.sessionId)) == session.sessionId;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: active
          ? scheme.primaryContainer.withValues(alpha: 0.6)
          : Colors.transparent,
      child: CivSheetRow(
        key: ValueKey('drawer-session-${session.sessionId}'),
        title: ChatWording.sessionName(session.name),
        leading: RowMedallion(active ? Icons.edit_outlined : Icons.chat_bubble_outline),
        trailing: SessionMenu(session: session),
        lines: [
          MutedText(countOf(session.messageCount, 'message')),
          if (session.tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final tag in session.tags)
                    InkTag(tag,
                        onDeleted: () => removeSessionTag(context, session.sessionId, tag)),
                ],
              ),
            ),
        ],
        onTap: () {
          ref.read(chatProvider.notifier).setSessionId(
                session.sessionId,
                name: session.name,
                tags: session.tags,
              );
          Navigator.pop(context);
        },
      ),
    );
  }
}
