import 'package:flutter/material.dart';

/// Asks for a text; null when cancelled, otherwise trimmed and never empty.
/// Enter confirms a one-line prompt. E2E keys: `prompt-field`, `prompt-confirm`.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String confirm,
  String initial = '',
  String? hint,
  bool multiline = false,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _TextPrompt(
        title: title,
        confirm: confirm,
        initial: initial,
        hint: hint,
        multiline: multiline,
      ),
    );

/// Asks to confirm; true only on the confirm button. E2E key: `confirm-yes`.
Future<bool> askConfirmation(
  BuildContext context, {
  required String title,
  required String text,
  required String confirm,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const ValueKey('confirm-yes'),
            style: danger
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error, foregroundColor: scheme.onError)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirm),
          ),
        ],
      );
    },
  );
  return ok ?? false;
}

/// Stateful only to own (and dispose) the text controller.
class _TextPrompt extends StatefulWidget {
  const _TextPrompt({
    required this.title,
    required this.confirm,
    required this.initial,
    required this.hint,
    required this.multiline,
  });

  final String title;
  final String confirm;
  final String initial;
  final String? hint;
  final bool multiline;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: widget.multiline ? 560 : 380,
          child: TextField(
            key: const ValueKey('prompt-field'),
            controller: _controller,
            autofocus: true,
            minLines: widget.multiline ? 3 : 1,
            maxLines: widget.multiline ? 14 : 1,
            decoration: InputDecoration(hintText: widget.hint),
            onSubmitted: widget.multiline ? null : (_) => _confirm(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const ValueKey('prompt-confirm'),
            onPressed: _confirm,
            child: Text(widget.confirm),
          ),
        ],
      );
}
