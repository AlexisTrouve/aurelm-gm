import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/grimoire/grimoire.dart';

/// The parchment sheet holding the session list or the conversation: same paper and
/// gold frame as the detail sheets, centred so a wide window does not stretch it.
class ChatSheet extends StatelessWidget {
  const ChatSheet({super.key, required this.child, this.maxWidth = 1040});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ParchmentPanel(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
              // A Material of its own: ink ripples of the rows would otherwise be
              // painted on the scaffold, under the parchment.
              child: Material(type: MaterialType.transparency, child: child),
            ),
          ),
        ),
      );
}

/// Centres messages and composer on one column narrow enough to read long answers.
class ReadingColumn extends StatelessWidget {
  const ReadingColumn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 820),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          width: double.infinity,
          child: child,
        ),
      );
}

/// A sheet with nothing to list: emblem, serif title, explanation, what to do.
class SheetMessage extends StatelessWidget {
  const SheetMessage({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      // Scrolls rather than overflows in the smallest window.
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primaryContainer.withValues(alpha: 0.5),
                  border: Border.all(color: scheme.outline),
                ),
                child: Icon(icon, size: 34, color: scheme.primary),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: GrimoireFonts.serif,
                  fontWeight: FontWeight.w700,
                  fontSize: 27,
                  color: scheme.primary,
                ),
              ),
              OrnateDivider(color: scheme.primary),
              if (text != null)
                Text(
                  text!,
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.5, color: scheme.onSurfaceVariant),
                ),
              if (action != null) ...[const SizedBox(height: 20), action!],
            ],
          ),
        ),
      ),
    );
  }
}
