import 'package:flutter/material.dart';

/// A column that shows its first [initial] children, then the rest on demand.
///
/// WHY: in a narrow sheet one long section (dozens of relations) would push the
/// next ones out of reach. The remainder is announced with its exact count.
class ShowMoreList extends StatefulWidget {
  const ShowMoreList({
    super.key,
    required this.children,
    required this.initial,
    required this.moreLabel,
  });

  final List<Widget> children;
  final int initial;

  /// Button text for the number of children still folded.
  final String Function(int hidden) moreLabel;

  @override
  State<ShowMoreList> createState() => _ShowMoreListState();
}

class _ShowMoreListState extends State<ShowMoreList> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final hidden = widget.children.length - widget.initial;
    // Folding a single row away would cost as much room as showing it.
    final foldable = hidden > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...(foldable && !_open ? widget.children.take(widget.initial) : widget.children),
        if (foldable)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _open = !_open),
              child: Text(_open ? 'Réduire' : widget.moreLabel(hidden)),
            ),
          ),
      ],
    );
  }
}
