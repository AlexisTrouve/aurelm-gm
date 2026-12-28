import 'package:flutter/material.dart';

import '../../../widgets/grimoire/grimoire.dart';
import 'turn_text_search.dart';

/// Search line under the sheet's header: query, rank of the current match,
/// previous / next. Enter goes to the next match.
///
/// E2E keys: `turn-search-field`, `turn-search-count`, `turn-search-previous`,
/// `turn-search-next`.
class TurnSearchBar extends StatefulWidget {
  const TurnSearchBar({super.key, required this.search, required this.focusNode});

  final TurnTextSearch search;
  final FocusNode focusNode;

  @override
  State<TurnSearchBar> createState() => _TurnSearchBarState();
}

class _TurnSearchBarState extends State<TurnSearchBar> {
  late final _controller = TextEditingController(text: widget.search.query);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final search = widget.search;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      // The arrows belong to the field: clicking them must not take its focus,
      // or Enter stops working after the first click.
      child: TextFieldTapRegion(child: _buildRow(search, scheme)),
    );
  }

  Widget _buildRow(TurnTextSearch search, ColorScheme scheme) => Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('turn-search-field'),
              controller: _controller,
              focusNode: widget.focusNode,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Rechercher dans ce tour…',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              ),
              onChanged: search.search,
              // Not onSubmitted: that one gives the focus away on every Enter.
              onEditingComplete: () => search.step(1),
            ),
          ),
          if (search.query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 10, right: 4),
              child: Text(
                search.count == 0
                    ? 'Aucun résultat'
                    : '${search.position} sur ${search.count}',
                key: const ValueKey('turn-search-count'),
                style: TextStyle(
                  fontSize: 12.5,
                  color: search.count == 0 ? scheme.onSurfaceVariant : scheme.primary,
                ),
              ),
            ),
          if (search.count > 1) ...[
            SheetAction(
              key: const ValueKey('turn-search-previous'),
              icon: Icons.keyboard_arrow_up,
              tooltip: 'Résultat précédent',
              onPressed: () => search.step(-1),
            ),
            SheetAction(
              key: const ValueKey('turn-search-next'),
              icon: Icons.keyboard_arrow_down,
              tooltip: 'Résultat suivant (Entrée)',
              onPressed: () => search.step(1),
            ),
          ],
        ],
      );
}
