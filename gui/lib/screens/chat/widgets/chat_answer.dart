import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../providers/lore_links_provider.dart';
import 'chat_lore_links.dart';

/// Text of an answer: Markdown set for long reading (same body and heading sizes as
/// the turn sheet), the names it mentions linked to their sheets.
class ChatAnswer extends ConsumerWidget {
  const ChatAnswer(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MarkdownBody(
        // Links are found in a background isolate: raw text first, linked text once ready.
        data: ref.watch(loreLinkTextProvider(text)).valueOrNull ?? text,
        styleSheet: _style(Theme.of(context).colorScheme),
        onTapLink: (_, href, __) {
          if (href != null) openLoreLink(context, ref, href);
        },
      );

  static MarkdownStyleSheet _style(ColorScheme scheme) {
    final body = TextStyle(
      fontFamily: GrimoireFonts.sans,
      fontSize: 15.5,
      height: 1.65,
      color: scheme.onSurface,
    );
    TextStyle heading(double size) => TextStyle(
          fontFamily: GrimoireFonts.serif,
          fontWeight: FontWeight.w700,
          fontSize: size,
          height: 1.25,
          color: scheme.primary,
          fontFeatures: GrimoireFonts.liningFigures,
        );
    final code = TextStyle(
      fontFamily: 'monospace',
      fontSize: 13.5,
      height: 1.5,
      color: scheme.onSurface,
      backgroundColor: scheme.surfaceContainerHigh,
    );
    return MarkdownStyleSheet(
      p: body,
      // Same ink as the text, underlined in gold: an answer dense with names must not
      // turn into a page of coloured words.
      a: TextStyle(
        color: scheme.onSurface,
        decoration: TextDecoration.underline,
        decorationColor: scheme.primary.withValues(alpha: 0.7),
      ),
      strong: const TextStyle(fontWeight: FontWeight.w700),
      em: const TextStyle(fontStyle: FontStyle.italic),
      del: const TextStyle(decoration: TextDecoration.lineThrough),
      h1: heading(25),
      h2: heading(22.5),
      h3: heading(20.5),
      h4: heading(19),
      h5: heading(18),
      h6: heading(18),
      h1Padding: const EdgeInsets.only(top: 10),
      h2Padding: const EdgeInsets.only(top: 10),
      h3Padding: const EdgeInsets.only(top: 6),
      blockSpacing: 12,
      listIndent: 22,
      listBullet: body.copyWith(color: scheme.primary),
      checkbox: body.copyWith(color: scheme.primary),
      code: code,
      codeblockPadding: const EdgeInsets.all(12),
      codeblockDecoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(3),
      ),
      blockquote:
          body.copyWith(color: scheme.onSurfaceVariant, fontStyle: FontStyle.italic),
      blockquotePadding: const EdgeInsets.only(left: 12),
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: scheme.outline, width: 2)),
      ),
      tableHead: body.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
      tableBody: body.copyWith(fontSize: 14),
      tableHeadAlign: TextAlign.start,
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      tableBorder: TableBorder.all(color: scheme.outlineVariant),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
    );
  }
}
