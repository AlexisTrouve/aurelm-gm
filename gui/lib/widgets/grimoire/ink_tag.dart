import 'package:flutter/material.dart';

/// A quiet keyword: small ink text in a thin gold outline.
///
/// WHY not a coloured Chip: a row of tags each in its own hue shouts louder than
/// the title it qualifies. Here every tag has the same ink; the word is the signal.
/// HOW: pass [onDeleted] in edit forms to get a remove cross.
class InkTag extends StatelessWidget {
  const InkTag(this.label, {super.key, this.onDeleted});

  final String label;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, height: 1.3, color: scheme.onSurfaceVariant),
            ),
          ),
          if (onDeleted != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: InkResponse(
                radius: 12,
                onTap: onDeleted,
                child: Tooltip(
                  message: 'Retirer $label',
                  child: Icon(Icons.close, size: 14, color: scheme.onSurfaceVariant),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
