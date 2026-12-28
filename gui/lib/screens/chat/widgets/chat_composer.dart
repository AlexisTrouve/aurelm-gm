import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../providers/chat_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import '../chat_message_format.dart';
import 'chat_settings.dart';
import 'chat_user_card.dart';

/// Where the GM writes: what the message carries (quote, files), the text field, and
/// how it will be answered.
///
/// E2E keys: `chat-input`, `chat-attach`, `chat-send`, `chat-attachment-<n>`.
class ChatComposer extends StatelessWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSend,
    required this.onAttach,
    required this.attachments,
    required this.onDetach,
    required this.quoted,
    required this.onClearQuote,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// False while the bot is offline.
  final bool enabled;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final List<ChatAttachment> attachments;
  final ValueChanged<int> onDetach;
  final ChatMessage? quoted;
  final VoidCallback onClearQuote;

  /// Enter sends, Shift+Enter is left to the field (new line).
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.enter ||
        HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    if (enabled) onSend();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (quoted != null) ChatQuotePreview(message: quoted!, onClear: onClearQuote),
          if (attachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final (i, file) in attachments.indexed)
                    InkTag(file.name,
                        key: ValueKey('chat-attachment-$i'), onDeleted: () => onDetach(i)),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                key: const ValueKey('chat-attach'),
                onPressed: enabled ? onAttach : null,
                icon: const Icon(Icons.attach_file),
                iconSize: 20,
                tooltip: 'Joindre un fichier texte',
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Focus(
                  onKeyEvent: _onKey,
                  child: TextField(
                    key: const ValueKey('chat-input'),
                    controller: controller,
                    focusNode: focusNode,
                    enabled: enabled,
                    // Bounded: a pasted chapter scrolls inside the field instead of
                    // covering the conversation.
                    maxLines: 8,
                    minLines: 1,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    style: const TextStyle(fontSize: 15, height: 1.45),
                    decoration: InputDecoration(
                      hintText: enabled
                          ? 'Posez une question (Maj+Entrée : nouvelle ligne)'
                          : 'Agent hors ligne : démarrez-le pour écrire',
                      hintMaxLines: 1,
                      isDense: true,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                key: const ValueKey('chat-send'),
                onPressed: enabled ? onSend : null,
                icon: const Icon(Icons.send),
                iconSize: 20,
                tooltip: 'Envoyer (Entrée)',
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(left: 46, top: 2, bottom: 6),
            child: ChatSettings(),
          ),
        ],
      );
}
