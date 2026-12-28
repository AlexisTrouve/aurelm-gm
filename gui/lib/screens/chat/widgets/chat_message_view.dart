import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/chat_sessions_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'chat_agent_steps.dart';
import 'chat_answer.dart';
import 'chat_dialogs.dart';
import 'chat_user_card.dart';

/// One message with the actions that appear when the pointer is over it, and
/// "Copier depuis ici" on right click.
///
/// E2E keys: `chat-msg-<index>`, `chat-msg-<index>-<action>` with action one of
/// copy, quote, edit, delete, fork, retry.
class ChatMessageView extends ConsumerStatefulWidget {
  const ChatMessageView({
    super.key,
    required this.message,
    required this.index,
    required this.onQuote,
  });

  final ChatMessage message;

  /// Position in the conversation: what the bot deletes, forks and edits from.
  final int index;
  final ValueChanged<ChatMessage> onQuote;

  @override
  ConsumerState<ChatMessageView> createState() => _ChatMessageViewState();
}

class _ChatMessageViewState extends ConsumerState<ChatMessageView> {
  bool _hovered = false;

  ChatNotifier get _chat => ref.read(chatProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final fromGm = message.role == ChatRole.user;
    return GestureDetector(
      key: ValueKey('chat-msg-${widget.index}'),
      onSecondaryTapDown: _showContextMenu,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment:
                fromGm ? CrossAxisAlignment.end : CrossAxisAlignment.stretch,
            children: [
              if (fromGm)
                ChatUserCard(message.content)
              else ...[
                const _AgentName(),
                const SizedBox(height: 8),
                AgentSteps(message),
                if (message.content.isNotEmpty) ChatAnswer(message.content),
              ],
              Padding(
                padding: const EdgeInsets.only(top: 4),
                // Always laid out, so hovering does not move the text being read.
                child: AnimatedOpacity(
                  opacity: _hovered ? 1 : 0,
                  duration: const Duration(milliseconds: 120),
                  child: Wrap(children: fromGm ? _gmActions() : _agentActions()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _gmActions() => [
        _action('copy', Icons.copy_outlined, 'Copier', () => _chat.copyMessage(widget.index)),
        _action('quote', Icons.format_quote, 'Citer', () => widget.onQuote(widget.message)),
        _action('edit', Icons.edit_outlined, 'Modifier', _edit),
        _action('delete', Icons.delete_outline, 'Supprimer', _delete,
            color: Theme.of(context).colorScheme.error),
      ];

  List<Widget> _agentActions() => [
        _action('copy', Icons.copy_outlined, 'Copier', () => _chat.copyMessage(widget.index)),
        _action('quote', Icons.format_quote, 'Citer', () => widget.onQuote(widget.message)),
        _action('fork', Icons.fork_right, 'Dupliquer la discussion jusqu\'ici', () async {
          await _chat.duplicateCurrentSessionFrom(widget.index);
          if (mounted) ref.invalidate(filteredSessionsProvider);
        }),
        _action('retry', Icons.refresh, 'Réessayer', () => _chat.retryMessage(widget.index)),
      ];

  Widget _action(String id, IconData icon, String tooltip, VoidCallback onTap,
          {Color? color}) =>
      IconButton(
        key: ValueKey('chat-msg-${widget.index}-$id'),
        icon: Icon(icon),
        iconSize: 16,
        color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 30, height: 28),
        style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        onPressed: onTap,
      );

  Future<void> _showContextMenu(TapDownDetails details) async {
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final copy = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(
        overlay.globalToLocal(details.globalPosition) & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem(
          key: ValueKey('chat-copy-from'),
          value: true,
          child: Text('Copier depuis ici'),
        ),
      ],
    );
    if (copy == true && mounted) _chat.copyConversationFrom(widget.index);
  }

  Future<void> _delete() async {
    final ok = await askConfirmation(
      context,
      title: 'Supprimer ce message ?',
      text: 'Ce message et tous ceux qui suivent seront supprimés définitivement.',
      confirm: 'Supprimer',
      danger: true,
    );
    if (ok && mounted) await _chat.deleteMessageFrom(widget.index);
  }

  /// Editing drops what follows and asks the agent again: warn, then take the text.
  Future<void> _edit() async {
    final ok = await askConfirmation(
      context,
      title: 'Modifier ce message ?',
      text: "Les messages suivants seront supprimés et l'agent répondra au nouveau texte.",
      confirm: 'Continuer',
    );
    if (!ok || !mounted) return;
    final text = await askText(
      context,
      title: 'Nouveau message',
      confirm: 'Envoyer',
      initial: widget.message.content,
      multiline: true,
    );
    if (text != null && mounted) await _chat.editMessage(widget.index, text);
  }
}

/// Compass and name opening each answer: the anchor the eye looks for when scrolling
/// back through long texts.
class _AgentName extends StatelessWidget {
  const _AgentName();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        const CompassEmblem(size: 20),
        const SizedBox(width: 8),
        Text(
          'Aurelm',
          style: TextStyle(
            fontFamily: GrimoireFonts.serif,
            fontWeight: FontWeight.w700,
            fontSize: 19,
            height: 1.1,
            color: scheme.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: FadingRule(color: scheme.primary)),
      ],
    );
  }
}
