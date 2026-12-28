import 'package:flutter/material.dart';

import '../../../providers/chat_provider.dart';
import '../chat_message_format.dart';
import 'chat_fold.dart';

/// What the GM wrote: a gold-tinted note on the right, with its quote and files as
/// cards. The agent's answers have no card at all, so the two never look alike.
class ChatUserCard extends StatelessWidget {
  const ChatUserCard(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: scheme.primaryContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: scheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final segment in parseChatMessage(message))
              switch (segment) {
                TextSegment(:final text) => Text(
                    text,
                    style: TextStyle(fontSize: 15, height: 1.5, color: scheme.onSurface),
                  ),
                QuoteSegment(:final role, :final content) => ChatFold(
                    key: const ValueKey('chat-quote'),
                    icon: Icons.format_quote,
                    tone: scheme.primary,
                    title: role,
                    detail: content.replaceAll('\n', ' '),
                    content: content,
                    italic: true,
                  ),
                FileSegment(:final name, :final content) => ChatFold(
                    key: ValueKey('chat-file-$name'),
                    icon: _fileIcon(name),
                    tone: scheme.secondary,
                    title: name,
                    detail: _size(content.length),
                    content: content,
                    monospace: true,
                  ),
              },
          ],
        ),
      ),
    );
  }

  static String _size(int chars) => chars >= 1024
      ? '${(chars / 1024).toStringAsFixed(1).replaceAll('.', ',')} Ko'
      : '$chars caractère${chars > 1 ? 's' : ''}';

  static IconData _fileIcon(String name) => switch (name.split('.').last.toLowerCase()) {
        'py' || 'dart' => Icons.code,
        'ts' || 'js' => Icons.javascript,
        'json' => Icons.data_object,
        'sql' => Icons.storage,
        'md' => Icons.description,
        'csv' => Icons.table_chart,
        'txt' => Icons.text_snippet,
        _ => Icons.insert_drive_file,
      };
}

/// Messages typed while the agent was busy, sent together when it finishes.
/// The cross takes the last one back, like Escape. E2E key: `chat-queue-cancel`.
class ChatQueuedCard extends StatelessWidget {
  const ChatQueuedCard({super.key, required this.queue, required this.onCancel});

  final List<String> queue;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('En attente',
                    style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
                IconButton(
                  key: const ValueKey('chat-queue-cancel'),
                  icon: const Icon(Icons.close),
                  iconSize: 15,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Retirer le dernier message en attente (Échap)',
                  onPressed: onCancel,
                ),
              ],
            ),
            Opacity(opacity: 0.55, child: ChatUserCard(queue.join('\n'))),
          ],
        ),
      );
}

/// One-line reminder, above the input, of the message the next one will quote.
/// E2E keys: `chat-quote-preview`, `chat-quote-clear`.
class ChatQuotePreview extends StatelessWidget {
  const ChatQuotePreview({super.key, required this.message, required this.onClear});

  final ChatMessage message;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('chat-quote-preview'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.1),
        border: Border(left: BorderSide(color: scheme.primary, width: 2)),
      ),
      child: Row(
        children: [
          Icon(Icons.format_quote, size: 16, color: scheme.primary),
          const SizedBox(width: 6),
          Text('${chatRoleName(message.role)} : ',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: scheme.primary)),
          Expanded(
            child: Text(
              message.content.replaceAll('\n', ' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ),
          IconButton(
            key: const ValueKey('chat-quote-clear'),
            icon: const Icon(Icons.close),
            iconSize: 16,
            visualDensity: VisualDensity.compact,
            tooltip: 'Ne plus citer',
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}
