import 'package:flutter/material.dart';

/// A one-line block that unfolds: reasoning, tool call, quote, file, summary.
///
/// WHY one widget: everything that is not the conversation itself (what the agent
/// thought or looked up, what a message carries) must stay out of the reader's way
/// and open the same way. [tone] and [icon] tell the kinds apart.
class ChatFold extends StatefulWidget {
  const ChatFold({
    super.key,
    required this.icon,
    required this.tone,
    required this.title,
    required this.content,
    this.detail = '',
    this.tooltip,
    this.italic = false,
    this.monospace = false,
  });

  final IconData icon;
  final Color tone;
  final String title;

  /// Muted text after the title, cut to the line.
  final String detail;

  /// Shown once unfolded.
  final String content;
  final String? tooltip;
  final bool italic;
  final bool monospace;

  @override
  State<ChatFold> createState() => _ChatFoldState();
}

class _ChatFoldState extends State<ChatFold> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final contrast = scheme.brightness == Brightness.dark ? Colors.white : Colors.black;
    // Same shift as the wax seals: readable on both papers, hue kept.
    final ink = Color.lerp(widget.tone, contrast, 0.35)!;

    final header = InkWell(
      onTap: () => setState(() => _open = !_open),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          children: [
            Icon(widget.icon, size: 16, color: ink),
            const SizedBox(width: 8),
            // A row of its own: the width a short title leaves unused must not push
            // the chevron away from the edge.
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600, color: ink),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: Text(
                      widget.detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
            Icon(_open ? Icons.expand_less : Icons.expand_more,
                size: 18, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: widget.tone.withValues(alpha: 0.1),
        border: Border(left: BorderSide(color: widget.tone, width: 2)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            widget.tooltip == null
                ? header
                : Tooltip(
                    message: widget.tooltip!,
                    waitDuration: const Duration(milliseconds: 700),
                    child: header,
                  ),
            if (_open)
              // Bounded: a tool can return hundreds of lines, and folding it back must
              // not mean scrolling up to find the header.
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: Text(
                    widget.content,
                    style: TextStyle(
                      fontSize: widget.monospace ? 12.5 : 14,
                      height: 1.55,
                      fontFamily: widget.monospace ? 'monospace' : null,
                      fontStyle: widget.italic ? FontStyle.italic : null,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
