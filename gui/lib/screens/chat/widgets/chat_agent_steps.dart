import 'package:flutter/material.dart';

import '../../../core/theme/grimoire_palette.dart';
import '../../../providers/chat_provider.dart';
import '../chat_wording.dart';
import 'chat_fold.dart';

/// What the agent did before answering: its reasoning, then each tool it called.
///
/// Blue = reasoning, green = tool, so both stay distinct from the answer (plain ink)
/// and from each other. E2E keys: `chat-thinking-<n>`, `chat-tool-<n>` (n restarts in
/// each message).
class AgentSteps extends StatelessWidget {
  const AgentSteps(this.message, {super.key});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    // Reasoning was asked for this turn but the model answered without surfacing any:
    // correct adaptive behaviour on a simple question, not a broken toggle. Gated on
    // content: thinking streams before the answer, so once text is there none is coming.
    final answeredDirectly = message.thinkingRequested &&
        message.thinkingBlocks.isEmpty &&
        message.content.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, thinking) in message.thinkingBlocks.indexed)
          ChatFold(
            key: ValueKey('chat-thinking-$i'),
            icon: Icons.psychology_outlined,
            tone: GrimoireColors.waxBlue,
            title: 'Raisonnement',
            detail: thinking.trim().replaceAll(RegExp(r'\s+'), ' '),
            content: thinking,
            italic: true,
          ),
        if (answeredDirectly)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              "Réponse directe : le raisonnement n'apparaît que sur les questions complexes.",
              style: TextStyle(
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final (i, tool) in message.toolCalls.indexed)
          ChatFold(
            key: ValueKey('chat-tool-$i'),
            icon: Icons.manage_search,
            tone: GrimoireColors.waxGreen,
            title: ChatWording.tool(tool.name),
            detail: tool.inputSummary,
            tooltip: tool.name,
            content: tool.fullResult.isNotEmpty ? tool.fullResult : tool.resultSummary,
            monospace: true,
          ),
      ],
    );
  }
}

/// Strip above the composer while the agent works: running tools, how to stop.
class AgentWorking extends StatelessWidget {
  const AgentWorking({super.key, required this.pending});

  final List<PendingToolCall> pending;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(fontSize: 13, color: scheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tool in pending)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              children: [
                const SizedBox.square(
                  dimension: 13,
                  child: CircularProgressIndicator(strokeWidth: 1.6),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    [ChatWording.tool(tool.name), if (tool.inputSummary.isNotEmpty) tool.inputSummary]
                        .join(' : '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
              ],
            ),
          ),
        Text("L'agent travaille… Échap pour l'interrompre.",
            style: style.copyWith(fontStyle: FontStyle.italic)),
        const SizedBox(height: 6),
        const LinearProgressIndicator(minHeight: 2),
      ],
    );
  }
}

/// Marks where older messages were folded into a summary, readable on demand.
/// E2E key: `chat-summary`.
class ChatSummary extends StatelessWidget {
  const ChatSummary(this.message, {super.key});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final resume = message.messageType == MessageType.resume;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: ChatFold(
        key: const ValueKey('chat-summary'),
        icon: resume ? Icons.auto_stories : Icons.compress,
        tone: GrimoireColors.goldDim,
        title: resume ? 'Résumé de la discussion' : 'Historique compacté',
        content: message.content,
      ),
    );
  }
}
