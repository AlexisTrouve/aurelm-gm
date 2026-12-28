import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/bot_provider.dart';
import '../../providers/chat_sessions_provider.dart';
import '../../widgets/grimoire/grimoire.dart';
import '../civilization/widgets/civ_sheet_parts.dart';
import 'chat_wording.dart';
import 'widgets/bot_offline_message.dart';
import 'widgets/chat_sheet.dart';
import 'widgets/session_actions.dart';
import 'widgets/session_filters.dart';

/// The list of discussions with the agent, or how to start it when it is offline
/// (the discussions live behind the bot).
///
/// E2E keys: `session-create`, `session-<id>`; see also [SessionMenu] and
/// [SessionFilters].
class ChatSessionsScreen extends ConsumerWidget {
  const ChatSessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(botHealthProvider).valueOrNull == true;
    final starting = ref.watch(botStartingProvider);
    return Scaffold(
      body: ChatSheet(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: 'Discussions',
              emblem: Icons.forum_outlined,
              leading: StatusSeal(
                label: online
                    ? 'Agent en ligne'
                    : starting
                        ? 'Agent en démarrage'
                        : 'Agent hors ligne',
                tone: online
                    ? SealTone.success
                    : starting
                        ? SealTone.neutral
                        : SealTone.danger,
              ),
              actions: [
                if (online)
                  FilledButton.icon(
                    key: const ValueKey('session-create'),
                    onPressed: () => createSession(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nouvelle discussion'),
                  ),
              ],
            ),
            Expanded(child: online ? const _SessionList() : const BotOfflineMessage()),
          ],
        ),
      ),
    );
  }
}

class _SessionList extends ConsumerWidget {
  const _SessionList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(sessionsFilterProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: SessionFilters(),
        ),
        Expanded(
          child: ref.watch(filteredSessionsProvider).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const SheetMessage(
                  icon: Icons.error_outline,
                  title: 'Discussions illisibles',
                  text: "Le bot n'a pas renvoyé la liste.",
                ),
                data: (sessions) => sessions.isEmpty
                    ? SheetMessage(
                        icon: Icons.chat_bubble_outline,
                        title: filter.archived
                            ? 'Aucune discussion archivée'
                            : 'Aucune discussion',
                        text: filter.selectedTag == null
                            ? null
                            : 'Avec le tag « ${filter.selectedTag} ».',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        itemCount: sessions.length,
                        itemBuilder: (_, i) => _SessionRow(sessions[i]),
                      ),
              ),
        ),
      ],
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow(this.session);

  final ChatSessionPreview session;

  @override
  Widget build(BuildContext context) => CivSheetRow(
        key: ValueKey('session-${session.sessionId}'),
        title: ChatWording.sessionName(session.name),
        leading: RowMedallion(session.archived
            ? Icons.inventory_2_outlined
            : Icons.chat_bubble_outline),
        trailing: SessionMenu(session: session),
        lines: [
          if (session.lastMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              // One paragraph: the raw excerpt may start with line breaks.
              child: MutedText(session.lastMessage!.replaceAll(RegExp(r'\s+'), ' '),
                  maxLines: 2),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MutedText(countOf(session.messageCount, 'message')),
              for (final tag in session.tags) InkTag(tag),
            ],
          ),
        ],
        onTap: () => context.go('/chat', extra: session.sessionId),
      );
}
