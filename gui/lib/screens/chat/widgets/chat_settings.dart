import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/chat_provider.dart';
import '../chat_wording.dart';

/// How the next answer is produced: model, reasoning effort, visible reasoning.
///
/// WHY under the input: they apply to the message about to be sent, not to the
/// conversation. The models and levels come from the bot; while it has sent none,
/// the matching picker is hidden. E2E keys: `chat-model`, `chat-effort`,
/// `chat-thinking-toggle`.
class ChatSettings extends ConsumerWidget {
  const ChatSettings({super.key});

  /// Levels worth warning about: they visibly slow a turn down.
  static const _slowLevels = {'xhigh', 'max'};

  /// The GM's choice, else the bot's default, else the first option.
  static String _current(List<String> options, String? chosen, String fallback) =>
      options.contains(chosen)
          ? chosen!
          : (options.contains(fallback) ? fallback : options.first);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offer = ref.watch(chatModelsProvider).valueOrNull;
    final models = offer?.models ?? const <String>[];
    final efforts = offer?.efforts ?? const <String>[];
    final thinking = ref.watch(showThinkingProvider);
    final scheme = Theme.of(context).colorScheme;

    final model = models.isEmpty
        ? null
        : _current(models, ref.watch(selectedModelProvider), offer!.defaultModel);
    final effort = efforts.isEmpty
        ? null
        : _current(efforts, ref.watch(selectedEffortProvider), offer!.defaultEffort);

    return Wrap(
      spacing: 14,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (model != null)
          Tooltip(
            message: 'Modèle qui répondra au prochain message',
            child: _Picker(
              key: const ValueKey('chat-model'),
              value: model,
              options: models,
              onPicked: (m) {
                ref.read(selectedModelProvider.notifier).state = m;
                ref.read(chatProvider.notifier).setModel(m);
              },
            ),
          ),
        if (effort != null)
          Tooltip(
            message: 'Effort de raisonnement\nTrès élevé et maximal : nettement plus lent',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.bolt,
                  size: 16,
                  color: _slowLevels.contains(effort)
                      ? scheme.error
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 3),
                _Picker(
                  key: const ValueKey('chat-effort'),
                  value: effort,
                  options: efforts,
                  label: (e) => 'Effort ${ChatWording.effort(e)}',
                  onPicked: (e) {
                    ref.read(selectedEffortProvider.notifier).state = e;
                    ref.read(chatProvider.notifier).setEffort(e);
                  },
                ),
              ],
            ),
          ),
        // Honest wording (measured): the classic models stream their reasoning whatever
        // this says, the strongest fill it only on complex questions.
        Tooltip(
          message: thinking
              ? 'Raisonnement demandé. Les modèles forts ne le montrent que sur les '
                  'questions complexes.'
              : "Demander à l'agent de montrer son raisonnement",
          child: TextButton.icon(
            key: const ValueKey('chat-thinking-toggle'),
            style: TextButton.styleFrom(
              foregroundColor: thinking ? scheme.primary : scheme.onSurfaceVariant,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
            ),
            icon: Icon(thinking ? Icons.psychology : Icons.psychology_outlined, size: 18),
            label: Text(thinking ? 'Raisonnement visible' : 'Raisonnement masqué'),
            onPressed: () {
              ref.read(showThinkingProvider.notifier).state = !thinking;
              ref.read(chatProvider.notifier).setShowThinking(!thinking);
            },
          ),
        ),
      ],
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({
    super.key,
    required this.value,
    required this.options,
    required this.onPicked,
    this.label = _same,
  });

  static String _same(String option) => option;

  final String value;
  final List<String> options;
  final String Function(String option) label;
  final ValueChanged<String> onPicked;

  @override
  Widget build(BuildContext context) => DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          icon: const Icon(Icons.expand_more, size: 18),
          // From the theme: a bare TextStyle here falls back to the system font.
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option,
                // Bounded: a long model id must not push the bar out of the sheet.
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Text(label(option), overflow: TextOverflow.ellipsis),
                ),
              ),
          ],
          onChanged: (option) {
            if (option != null) onPicked(option);
          },
        ),
      );
}
