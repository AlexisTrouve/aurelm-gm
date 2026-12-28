import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// A verbatim extract of a turn, folded behind its label.
///
/// WHY foldable: it is evidence, read when in doubt; several resolution attempts
/// with their quotes open would bury the attempts themselves.
class SubjectQuote extends StatefulWidget {
  const SubjectQuote(this.quote, {super.key, this.initiallyOpen = false});

  final String quote;
  final bool initiallyOpen;

  @override
  State<SubjectQuote> createState() => _SubjectQuoteState();
}

class _SubjectQuoteState extends State<SubjectQuote> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.format_quote, size: 15, color: scheme.onSurfaceVariant),
                const SizedBox(width: 4),
                Text('Extrait du tour',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                Icon(_open ? Icons.expand_less : Icons.expand_more,
                    size: 16, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
        if (_open)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 2, 0, 2),
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: scheme.primary, width: 2)),
            ),
            child: Text(
              widget.quote,
              style: TextStyle(
                fontFamily: GrimoireFonts.serif,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
                fontSize: 17,
                height: 1.3,
                fontFeatures: GrimoireFonts.liningFigures,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
