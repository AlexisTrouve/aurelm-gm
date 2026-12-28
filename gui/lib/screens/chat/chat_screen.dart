import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/bot_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/chat_sessions_provider.dart';
import '../../widgets/common/side_panel.dart';
import 'chat_message_format.dart';
import 'widgets/bot_offline_message.dart';
import 'widgets/chat_agent_steps.dart';
import 'widgets/chat_composer.dart';
import 'widgets/chat_drawer.dart';
import 'widgets/chat_header.dart';
import 'widgets/chat_message_view.dart';
import 'widgets/chat_sheet.dart';
import 'widgets/chat_user_card.dart';

/// The conversation with the agent.
///
/// WHAT: one parchment sheet (header, messages, composer), the lore sheets opened
/// from an answer beside it, the other discussions in a drawer.
/// HOW: this file only holds what the parts share: the message being written (text,
/// quote, files), sending it, scrolling, and Escape. E2E keys: see each part.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.initialSessionId});

  /// Session to load on arrival; null resumes the current one.
  final String? initialSessionId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _focusNode = FocusNode();

  /// Our own scaffold: `Scaffold.of` could reach the shell's, which has no drawer.
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  final List<ChatAttachment> _attachments = [];
  ChatMessage? _quoted;

  @override
  void initState() {
    super.initState();
    // The draft lives in a provider so it survives leaving the screen.
    _controller.text = ref.read(chatInputTextProvider);
    _controller.addListener(
        () => ref.read(chatInputTextProvider.notifier).state = _controller.text);
    ref.listenManual(chatProvider, _onChatChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final id = widget.initialSessionId;
      if (id != null) ref.read(chatProvider.notifier).setSessionId(id);
      _jumpToBottom();
    });
  }

  void _onChatChanged(ChatState? before, ChatState now) {
    // A finished turn changed the session's count, excerpt and maybe its name.
    if (before?.loading == true && !now.loading) {
      ref.invalidate(filteredSessionsProvider);
    }
    // The draft was meant for the previous session.
    if (before != null && before.sessionId != now.sessionId) _controller.clear();
    if (!now.loading) _scrollToBottom();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _send() {
    final message = composeChatMessage(_controller.text,
        quoted: _quoted, attachments: _attachments);
    if (message.isEmpty) return;
    _controller.clear();
    setState(() {
      _attachments.clear();
      _quoted = null;
    });
    ref.read(chatProvider.notifier).send(message);
    _focusNode.requestFocus();
    _scrollToBottom();
  }

  Future<void> _attach() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'md', 'json', 'csv', 'py', 'dart', 'ts', 'js', 'sql'],
    );
    final file = result?.files.firstOrNull;
    if (file?.path == null) return;
    try {
      final content = await File(file!.path!).readAsString();
      if (mounted) setState(() => _attachments.add((name: file.name, content: content)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('« ${file!.name} » ne se lit pas comme du texte.')));
    }
  }

  /// Two frames: the list only knows its real extent after laying out new messages.
  void _afterLayout(void Function(double bottom) move) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) move(_scroll.position.maxScrollExtent);
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  void _scrollToBottom() => _afterLayout((bottom) => _scroll.animateTo(bottom,
      duration: const Duration(milliseconds: 300), curve: Curves.easeOut));

  void _jumpToBottom() => _afterLayout(_scroll.jumpTo);

  /// Compacts now and reports the outcome: tokens before → after, or why nothing
  /// was done.
  Future<void> _compact() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(
      key: ValueKey('chat-compact-progress'),
      content: Text('Compactage en cours…'),
      duration: Duration(minutes: 3),
    ));
    String report;
    try {
      final result = await ref.read(chatProvider.notifier).compactNow();
      report = result?.userMessage ?? 'Compactage impossible pendant une réponse.';
    } catch (_) {
      report = 'Compactage impossible : bot injoignable.';
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        key: const ValueKey('chat-compact-report'),
        content: Text(report),
      ));
  }

  /// Escape takes back the last queued message, else interrupts the agent.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    ref.read(chatProvider.notifier).cancelLast();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatProvider);
    final online = ref.watch(botHealthProvider).valueOrNull == true;
    return Focus(
      onKeyEvent: _onKey,
      child: SelectionArea(
        child: Scaffold(
          key: _scaffoldKey,
          drawer: const ChatDrawer(),
          body: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Expanded(
                  child: ChatSheet(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ChatHeader(
                          online: online,
                          onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
                          onCompact: _compact,
                        ),
                        Expanded(child: _messages(chat, online)),
                        if (chat.loading || chat.pendingTools.isNotEmpty)
                          ReadingColumn(child: AgentWorking(pending: chat.pendingTools)),
                        if (chat.error != null) _ErrorBanner(chat.error!),
                        const ReadingColumn(child: Divider(height: 14)),
                        ReadingColumn(
                          child: ChatComposer(
                            controller: _controller,
                            focusNode: _focusNode,
                            enabled: online,
                            onSend: _send,
                            onAttach: _attach,
                            attachments: _attachments,
                            onDetach: (i) => setState(() => _attachments.removeAt(i)),
                            quoted: _quoted,
                            onClearQuote: () => setState(() => _quoted = null),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // 440: the narrowest width the detail sheets are laid out for.
                SidePanel(width: math.max(440, box.maxWidth * 0.4)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _messages(ChatState chat, bool online) {
    final queued = chat.messageQueue.isNotEmpty;
    if (chat.messages.isEmpty && !queued) {
      return online
          ? const SheetMessage(
              icon: Icons.auto_awesome,
              title: "Interrogez l'agent",
              text: 'Posez une question sur le lore, les civilisations ou les entités.',
            )
          : const BotOfflineMessage();
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: chat.messages.length + (queued ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == chat.messages.length) {
          return ReadingColumn(
            child: ChatQueuedCard(
              queue: chat.messageQueue,
              onCancel: ref.read(chatProvider.notifier).cancelLast,
            ),
          );
        }
        final message = chat.messages[i];
        return ReadingColumn(
          child: message.messageType == MessageType.text
              ? ChatMessageView(
                  message: message,
                  index: i,
                  onQuote: (m) => setState(() => _quoted = m),
                )
              : ChatSummary(message),
        );
      },
    );
  }
}

/// Why the last turn failed. E2E key: `chat-error-close`.
class _ErrorBanner extends ConsumerWidget {
  const _ErrorBanner(this.error);

  final String error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: scheme.error),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: scheme.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              error,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: scheme.onErrorContainer),
            ),
          ),
          IconButton(
            key: const ValueKey('chat-error-close'),
            icon: const Icon(Icons.close, size: 18),
            color: scheme.onErrorContainer,
            tooltip: 'Fermer',
            onPressed: () => ref.read(chatProvider.notifier).dismissError(),
          ),
        ],
      ),
    );
  }
}
