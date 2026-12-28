import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/grimoire_palette.dart';
import '../../../providers/bot_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/chat_sessions_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import '../chat_wording.dart';

/// Header of the conversation: navigation, name and tags, bot state, context gauge,
/// actions.
///
/// WHY not [SheetHeader]: its tall title is right for a sheet one opens, but here
/// every line taken is a line of answer lost, all day long.
///
/// E2E keys: `chat-back`, `chat-drawer`, `chat-status`, `chat-gauge`,
/// `chat-compact-button`, `chat-new`, `chat-menu`, `chat-duplicate`, `chat-copy-all`.
class ChatHeader extends ConsumerWidget {
  const ChatHeader({
    super.key,
    required this.online,
    required this.onOpenDrawer,
    required this.onCompact,
  });

  final bool online;
  final VoidCallback onOpenDrawer;
  final VoidCallback onCompact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(chatProvider);
    final scheme = Theme.of(context).colorScheme;
    final hasSession = chat.sessionId != null;

    final navigation = [
      if (hasSession) ...[
        SheetAction(
          key: const ValueKey('chat-back'),
          icon: Icons.arrow_back,
          tooltip: 'Liste des discussions',
          onPressed: () => context.go('/chat/sessions'),
        ),
        SheetAction(
          key: const ValueKey('chat-drawer'),
          icon: Icons.menu,
          tooltip: 'Discussions',
          onPressed: onOpenDrawer,
        ),
      ],
    ];
    final actions = [
      if (chat.inputTokens > 0) _ContextGauge(tokens: chat.inputTokens),
      if (hasSession)
        IconButton(
          key: const ValueKey('chat-compact-button'),
          icon: const Icon(Icons.compress),
          iconSize: 19,
          color: scheme.onSurfaceVariant,
          tooltip: 'Compacter la conversation',
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          padding: EdgeInsets.zero,
          style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          // Compacting mid-turn would race the turn's own persistence.
          onPressed: chat.loading ? null : onCompact,
        ),
      SheetAction(
        key: const ValueKey('chat-new'),
        icon: Icons.add_comment_outlined,
        tooltip: 'Nouvelle discussion',
        onPressed: () => startNewSession(ref),
      ),
      const _ConversationMenu(),
    ];
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tooltip(
          message: ChatWording.sessionName(chat.sessionName),
          waitDuration: const Duration(milliseconds: 700),
          child: Text(
            ChatWording.sessionName(chat.sessionName),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: GrimoireFonts.serif,
              fontWeight: FontWeight.w700,
              fontSize: 26,
              height: 1.15,
              color: scheme.primary,
              fontFeatures: GrimoireFonts.liningFigures,
            ),
          ),
        ),
        if (chat.sessionTags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [for (final tag in chat.sessionTags) InkTag(tag)],
            ),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, box) {
          // A lore sheet open beside the conversation can halve its width: the title
          // then takes its own line, and the bot state shrinks to its seal.
          final wide = box.maxWidth >= 660;
          final status = _BotStatus(online: online, compact: box.maxWidth < 520);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide)
                Row(children: [
                  ...navigation,
                  const SizedBox(width: 6),
                  Expanded(child: title),
                  const SizedBox(width: 10),
                  status,
                  ...actions,
                ])
              else ...[
                Row(children: [...navigation, const Spacer(), status, ...actions]),
                const SizedBox(height: 2),
                title,
              ],
              const SizedBox(height: 4),
              OrnateDivider(height: 14, color: scheme.primary),
            ],
          );
        },
      ),
    );
  }
}

/// Leaves the current conversation for a new empty one.
Future<void> startNewSession(WidgetRef ref) async {
  // The drawer asking for it closes at once: its ref would be dead after the await.
  final container = ProviderScope.containerOf(ref.context, listen: false);
  await container.read(chatProvider.notifier).newSession();
  container.invalidate(filteredSessionsProvider);
}

class _BotStatus extends ConsumerWidget {
  const _BotStatus({required this.online, required this.compact});

  final bool online;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (label, tone) = online
        ? ('En ligne', SealTone.success)
        : ref.watch(botStartingProvider)
            ? ('Démarrage…', SealTone.neutral)
            : ('Hors ligne', SealTone.danger);
    return Padding(
      key: const ValueKey('chat-status'),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: compact
          ? Tooltip(message: label, child: Icon(Icons.circle, size: 13, color: tone.wax))
          : StatusSeal(label: label, tone: tone),
    );
  }
}

/// How full the agent's context is.
class _ContextGauge extends StatelessWidget {
  const _ContextGauge({required this.tokens});

  final int tokens;

  /// The bot's AUTO_COMPACT_TOKENS (bot/server.py): the gauge is full exactly when
  /// the bot compacts by itself.
  static const _max = 60000;

  @override
  Widget build(BuildContext context) {
    final ratio = tokens / _max;
    final color = ratio < 0.5
        ? GrimoireColors.waxGreen
        : ratio < 0.8
            ? GrimoireColors.waxAmber
            : GrimoireColors.waxRed;
    final count = tokens < 1000
        ? '$tokens'
        : '${(tokens / 1000).toStringAsFixed(1).replaceAll('.', ',')}k';
    return Tooltip(
      message: 'Contexte : $tokens tokens sur $_max.\n'
          'Une fois pleine, la discussion est compactée automatiquement.',
      child: Padding(
        key: const ValueKey('chat-gauge'),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$count / 60k',
                style: TextStyle(
                    fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 3),
            // Painted bars rather than a progress indicator, which means "loading".
            Container(
              width: 70,
              height: 4,
              alignment: Alignment.centerLeft,
              color: Theme.of(context).colorScheme.outlineVariant,
              child: FractionallySizedBox(
                widthFactor: ratio.clamp(0.0, 1.0),
                child: ColoredBox(color: color, child: const SizedBox.expand()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationMenu extends ConsumerWidget {
  const _ConversationMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<VoidCallback>(
        key: const ValueKey('chat-menu'),
        icon: const Icon(Icons.more_vert),
        iconSize: 19,
        iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
        tooltip: 'Actions sur la discussion',
        onSelected: (run) => run(),
        itemBuilder: (_) => [
          PopupMenuItem(
            key: const ValueKey('chat-duplicate'),
            value: () async {
              await ref.read(chatProvider.notifier).duplicateCurrentSession();
              if (context.mounted) ref.invalidate(filteredSessionsProvider);
            },
            child: const Text('Dupliquer la discussion'),
          ),
          PopupMenuItem(
            key: const ValueKey('chat-copy-all'),
            value: () => ref.read(chatProvider.notifier).copyConversation(),
            child: const Text('Copier la conversation'),
          ),
        ],
      );
}
