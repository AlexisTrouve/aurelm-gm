import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../utils/lore_linker.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'turn_text_search.dart';

/// Who is speaking in a stretch of the turn.
enum TurnVoice {
  gm('Récit du MJ', 'MJ', SealTone.neutral),
  player('Réponse du joueur', 'Joueur', SealTone.info),

  /// Segments whose author was not recorded.
  unknown('Contenu du tour', null, SealTone.neutral);

  const TurnVoice(this.title, this.seal, this.tone);
  final String title;
  final String? seal;
  final SealTone tone;
}

/// One voice of the turn: section title, author's seal, then the text along a rule
/// in the seal's colour, so a reader landing mid-text still knows who is speaking.
/// E2E key: `turn-text-<voice>`.
class TurnVoiceSection extends StatelessWidget {
  const TurnVoiceSection({
    super.key,
    required this.voice,
    required this.text,
    required this.entityLinks,
  });

  final TurnVoice voice;
  final String text;
  final Map<String, int> entityLinks;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GrimoireSectionTitle(
              voice.title,
              trailing: voice.seal == null
                  ? null
                  : StatusSeal(label: voice.seal!, tone: voice.tone),
            ),
            const SizedBox(height: 8),
            Container(
              key: ValueKey('turn-text-${voice.name}'),
              padding: const EdgeInsets.only(left: 14),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: voice.tone.wax, width: 2)),
              ),
              child: TurnText(text, entityLinks: entityLinks),
            ),
          ],
        ),
      );
}

/// Markdown of a turn, set for long reading, with the names of the turn's entities
/// ([entityLinks]: canonical name → id) linked to their sheets.
class TurnText extends StatelessWidget {
  const TurnText(this.text, {super.key, this.entityLinks = const {}, this.italic = false});

  final String text;
  final Map<String, int> entityLinks;
  final bool italic;

  String _withLinks() {
    // Longest first, as injectLoreLinks requires: "Caste du Vent" before "Vent".
    final names = entityLinks.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    return injectLoreLinks(text, {
      for (final name in names)
        name: LoreLink(
          id: entityLinks[name]!,
          type: LoreLinkType.entity,
          route: '/entities/${entityLinks[name]}',
        ),
    });
  }

  void _follow(BuildContext context, String? href) {
    if (href == null) return;
    if (href.startsWith('/')) {
      context.push(href);
      return;
    }
    // lore://entity/12, written by injectLoreLinks. Web links stay inert.
    final uri = Uri.tryParse(href);
    if (uri == null || uri.scheme != 'lore') return;
    context.push('/entities/${uri.pathSegments.last}');
  }

  @override
  Widget build(BuildContext context) => Searchable(
        child: MarkdownBody(
          data: _withLinks(),
          // Selection comes from the sheet's SelectionArea, across paragraphs.
          selectable: false,
          styleSheet: _styleSheet(context),
          onTapLink: (_, href, __) => _follow(context, href),
        ),
      );

  MarkdownStyleSheet _styleSheet(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final body = TextStyle(
      fontFamily: GrimoireFonts.sans,
      fontSize: 15.5,
      height: 1.65,
      color: scheme.onSurface,
      fontStyle: italic ? FontStyle.italic : null,
    );
    TextStyle heading(double size) => TextStyle(
          fontFamily: GrimoireFonts.serif,
          fontWeight: FontWeight.w700,
          fontSize: size,
          height: 1.25,
          color: scheme.primary,
          fontFeatures: GrimoireFonts.liningFigures,
        );
    return MarkdownStyleSheet(
      p: body,
      // Same ink as the text, underlined in gold: a page dense with names must
      // not turn into a page of coloured words.
      a: TextStyle(
        color: scheme.onSurface,
        decoration: TextDecoration.underline,
        decorationColor: scheme.primary.withValues(alpha: 0.7),
      ),
      strong: const TextStyle(fontWeight: FontWeight.w700),
      em: const TextStyle(fontStyle: FontStyle.italic),
      h1: heading(22),
      h2: heading(20.5),
      h3: heading(19),
      h4: heading(18),
      h5: heading(17),
      h6: heading(17),
      h1Padding: const EdgeInsets.only(top: 8),
      h2Padding: const EdgeInsets.only(top: 6),
      h3Padding: const EdgeInsets.only(top: 4),
      blockSpacing: 12,
      listIndent: 20,
      listBullet: body.copyWith(color: scheme.primary),
      code: body.copyWith(fontSize: 14, backgroundColor: scheme.surfaceContainerHigh),
      codeblockPadding: const EdgeInsets.all(10),
      codeblockDecoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(3),
      ),
      blockquote: body.copyWith(color: scheme.onSurfaceVariant, fontStyle: FontStyle.italic),
      blockquotePadding: const EdgeInsets.only(left: 12),
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: scheme.outline, width: 2)),
      ),
      tableHead: body.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      tableBody: body.copyWith(fontSize: 14),
      tableBorder: TableBorder.all(color: scheme.outlineVariant),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
    );
  }
}
