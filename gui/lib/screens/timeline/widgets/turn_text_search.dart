import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/theme/grimoire_palette.dart';
import '../../../utils/lore_linker.dart';

typedef _Match = ({RenderParagraph paragraph, TextSelection range});

/// Find-in-page over the rendered text of a turn.
///
/// WHAT: the query, how many matches are on the sheet, which one is current, and
/// how to scroll to it.
/// WHY on the rendered paragraphs and not on the Markdown source: the text keeps
/// its headings, bold and links while searching, a match may straddle a bold word,
/// and its exact line is known. A long turn is thousands of pixels tall, so
/// scrolling to "the block that contains it" would leave the reader lost.
/// HOW: [SearchableContent] calls [refresh] after each layout; only the text under
/// a [Searchable] counts.
class TurnTextSearch extends ChangeNotifier {
  TurnTextSearch({String? highlight})
      : _query = highlight ?? '',
        _open = highlight != null,
        _revealPending = highlight != null;

  final GlobalKey _contentKey = GlobalKey();
  String _query;
  bool _open;
  // Set when the sheet opens on a mention: scroll once, as soon as text is laid out.
  bool _revealPending;
  List<_Match> _matches = const [];
  int _current = 0;

  String get query => _query;
  bool get isOpen => _open;
  int get count => _matches.length;

  /// 1-based rank of the current match; 0 when there is none.
  int get position => _matches.isEmpty ? 0 : _current + 1;

  void open() {
    _open = true;
    notifyListeners();
  }

  void close() {
    _open = false;
    _query = '';
    _matches = const [];
    notifyListeners();
  }

  /// New search: jumps to its first match.
  void search(String query) {
    _query = query;
    _current = 0;
    _matches = _collect();
    notifyListeners();
    _reveal();
  }

  /// Moves to the next (+1) or previous (-1) match, wrapping around.
  void step(int delta) {
    if (_matches.isEmpty) return;
    _current = (_current + delta) % _matches.length;
    notifyListeners();
    _reveal();
  }

  /// Re-reads the paragraphs after a rebuild (edited summary, late entity links).
  void refresh() {
    final found = _collect();
    if (!listEquals(found, _matches)) {
      _matches = found;
      _current = found.isEmpty ? 0 : _current.clamp(0, found.length - 1);
      notifyListeners();
    }
    if (_revealPending) {
      _revealPending = false;
      _reveal();
    }
  }

  List<_Match> _collect() {
    final root = _contentKey.currentContext?.findRenderObject();
    if (_query.trim().isEmpty || root == null) return const [];
    final regex = fuzzyRegex(_query);
    final found = <_Match>[];
    void visit(RenderObject node, bool searchable) {
      if (searchable && node is RenderParagraph) {
        final text = node.text.toPlainText(includeSemanticsLabels: false);
        for (final m in regex.allMatches(text)) {
          found.add((
            paragraph: node,
            range: TextSelection(baseOffset: m.start, extentOffset: m.end),
          ));
        }
      }
      node.visitChildren((c) => visit(c, searchable || c is _RenderSearchable));
    }

    visit(root, false);
    return found;
  }

  void _reveal() {
    if (_matches.isEmpty) return;
    final match = _matches[_current];
    final boxes = match.paragraph.getBoxesForSelection(match.range);
    if (boxes.isEmpty) return;
    final position = Scrollable.of(_contentKey.currentContext!).position;
    final target = RenderAbstractViewport.of(match.paragraph)
        // ~30 % from the top: the lines before the match give it its context.
        .getOffsetToReveal(match.paragraph, 0.3, rect: boxes.first.toRect())
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    position.animateTo(target,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }
}

/// Marks its subtree as text the search looks into.
class Searchable extends SingleChildRenderObjectWidget {
  const Searchable({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSearchable();
}

class _RenderSearchable extends RenderProxyBox {}

/// The scrolled content of the sheet, with the matches of [search] washed in gold
/// behind the letters and the current one outlined.
/// E2E key: `turn-search-marks`.
class SearchableContent extends StatelessWidget {
  const SearchableContent({super.key, required this.search, required this.child});

  final TurnTextSearch search;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) search.refresh();
    });
    // Its own layer: scrolling moves the marks instead of measuring them again.
    return RepaintBoundary(
      key: const ValueKey('turn-search-marks'),
      child: CustomPaint(
        key: search._contentKey,
        painter: _MarksPainter(search, dark: Theme.of(context).brightness == Brightness.dark),
        child: child,
      ),
    );
  }
}

class _MarksPainter extends CustomPainter {
  _MarksPainter(this.search, {required this.dark}) : super(repaint: search);

  final TurnTextSearch search;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final root = search._contentKey.currentContext?.findRenderObject();
    if (root == null) return;
    // The ink keeps its colour, so the wash goes with the paper: dark gold under
    // light letters, bright yellow under dark ones.
    final wash = Paint()..color = dark ? const Color(0xFF6B4F14) : const Color(0xFFFFE066);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = dark ? GrimoireColors.goldBright : const Color(0xFF9A3326);
    for (final (i, match) in search._matches.indexed) {
      // A paragraph dropped by a rebuild stays listed until the next refresh().
      if (!match.paragraph.attached) continue;
      final toRoot = match.paragraph.getTransformTo(root);
      for (final box in match.paragraph.getBoxesForSelection(match.range)) {
        final mark = RRect.fromRectAndRadius(
          MatrixUtils.transformRect(toRoot, box.toRect()).inflate(1.5),
          const Radius.circular(2),
        );
        canvas.drawRRect(mark, wash);
        if (i == search._current) canvas.drawRRect(mark, rim);
      }
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) => old.search != search || old.dark != dark;
}
