import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/daos/turn_dao.dart';
import '../../providers/entity_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/turn_provider.dart';
import '../../widgets/common/error_view.dart';
import '../../widgets/common/loading_indicator.dart';
import '../../widgets/common/sheet_host.dart';
import '../../widgets/grimoire/grimoire.dart';
import '../entities/widgets/notes_menu_button.dart' show NoteAttachment;
import '../entities/widgets/notes_section.dart';
import 'widgets/turn_analysis.dart';
import 'widgets/turn_edit_form.dart';
import 'widgets/turn_entities.dart';
import 'widgets/turn_fields.dart';
import 'widgets/turn_lock_menu.dart';
import 'widgets/turn_search_bar.dart';
import 'widgets/turn_text.dart';
import 'widgets/turn_text_search.dart';

/// Turn sheet, laid out for the shell's 440–640 px parchment panel: header, summary,
/// the GM's text, the player's answer, then analysis, entities and notes. Editing
/// swaps the whole sheet for a [TurnEditForm].
///
/// [highlightText]: searched on opening (the wording of a mention, a former name).
class TurnDetailScreen extends ConsumerStatefulWidget {
  final int turnId;
  final String? highlightText;

  const TurnDetailScreen({super.key, required this.turnId, this.highlightText});

  @override
  ConsumerState<TurnDetailScreen> createState() => _TurnDetailScreenState();
}

class _TurnDetailScreenState extends ConsumerState<TurnDetailScreen> {
  late final _search = TurnTextSearch(highlight: widget.highlightText);
  // The sheet holds the focus itself, otherwise Ctrl+F has nowhere to land.
  final _sheetFocus = FocusNode(debugLabel: 'turn sheet');
  final _searchFocus = FocusNode(debugLabel: 'turn search');
  bool _editMode = false;

  @override
  void dispose() {
    _search.dispose();
    _sheetFocus.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _close() => closeSheet(context, fallback: '/timeline');

  void _toggleSearch() => _search.isOpen ? _closeSearch() : _openSearch();

  void _openSearch() {
    _search.open();
    // The field only exists on the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _search.close();
    _sheetFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return ref.watch(turnDetailDataProvider(widget.turnId)).when(
          loading: () => const Scaffold(body: LoadingIndicator()),
          error: (e, _) => Scaffold(body: ErrorView(message: e.toString())),
          data: (data) => switch (data) {
            null => Scaffold(
                body: Column(
                  children: [
                    SheetHeader(title: 'Tour introuvable', leading: _backButton()),
                  ],
                ),
              ),
            final d when _editMode => SelectionArea(
                child: TurnEditForm(
                  key: ValueKey(widget.turnId),
                  turn: d.turn,
                  onClose: () => setState(() => _editMode = false),
                ),
              ),
            final d => _buildSheet(d),
          },
        );
  }

  Widget _buildSheet(TurnDetailData data) {
    return ListenableBuilder(
      listenable: _search,
      // Built once per data change: a keystroke in the search field must not
      // parse the whole turn again.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        child: SearchableContent(search: _search, child: _buildBody(data)),
      ),
      builder: (context, content) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyF, control: true): _toggleSearch,
          if (_search.isOpen)
            const SingleActivator(LogicalKeyboardKey.escape): _closeSearch,
        },
        child: Focus(
          focusNode: _sheetFocus,
          autofocus: true,
          child: SelectionArea(
            child: Scaffold(
              body: Column(
                children: [
                  _buildHeader(data),
                  if (_search.isOpen)
                    TurnSearchBar(search: _search, focusNode: _searchFocus),
                  Expanded(child: content!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _backButton() => SheetAction(
        key: const ValueKey('turn-back'),
        icon: Icons.arrow_back,
        tooltip: 'Fermer la fiche',
        onPressed: _close,
      );

  Widget _buildHeader(TurnDetailData data) {
    final primary = Theme.of(context).colorScheme.primary;
    final turn = data.turn;
    final isFav = ref.watch(favoritesProvider).contains('turn_${turn.id}');
    return SheetHeader(
      title: turn.title ?? 'Tour ${turn.turnNumber}',
      emblem: Icons.auto_stories,
      leading: _backButton(),
      actions: [
        SheetAction(
          key: const ValueKey('turn-search'),
          icon: Icons.search,
          activeColor: _search.isOpen ? primary : null,
          tooltip: _search.isOpen ? 'Fermer la recherche (Échap)' : 'Rechercher (Ctrl+F)',
          onPressed: _toggleSearch,
        ),
        SheetAction(
          key: const ValueKey('turn-favorite'),
          icon: isFav ? Icons.star : Icons.star_border,
          activeColor: isFav ? primary : null,
          tooltip: isFav ? 'Retirer des favoris' : 'Ajouter aux favoris',
          onPressed: () =>
              ref.read(favoritesProvider.notifier).toggle('turn', turn.id, turn.civId),
        ),
        SheetAction(
          key: const ValueKey('turn-edit'),
          icon: Icons.edit_outlined,
          tooltip: 'Modifier',
          onPressed: () => setState(() => _editMode = true),
        ),
        TurnLockMenu(turn: turn),
      ],
    );
  }

  Widget _buildBody(TurnDetailData data) {
    final entities = ref.watch(turnEntitiesProvider(widget.turnId)).valueOrNull ?? [];
    final links = {for (final e in entities) e.entity.canonicalName: e.entity.id};
    final summary = data.turn.summary ?? '';

    // All the segments of one author read as a single text.
    final texts = <TurnVoice, List<String>>{for (final v in TurnVoice.values) v: []};
    for (final segment in data.segments) {
      final voice = switch (segment.source) {
        'gm' => TurnVoice.gm,
        'pj' => TurnVoice.player,
        _ => TurnVoice.unknown,
      };
      texts[voice]!.add(segment.content);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TurnFacts(data: data),
        if (summary.isNotEmpty) ...[
          const SizedBox(height: 16),
          const GrimoireSectionTitle('Résumé'),
          const SizedBox(height: 6),
          TurnText(summary, entityLinks: links, italic: true),
        ],
        for (final MapEntry(key: voice, value: parts) in texts.entries)
          if (parts.isNotEmpty)
            TurnVoiceSection(voice: voice, text: parts.join('\n\n'), entityLinks: links),
        TurnAnalysis(turn: data.turn),
        TurnEntities(entities: entities),
        const SizedBox(height: 16),
        OrnateDivider(color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 4),
        NotesSection(attachment: NoteAttachment.turn, attachmentId: widget.turnId),
      ],
    );
  }
}

/// The lines under the title: number, civ, mention count, type, in-game period.
class _TurnFacts extends StatelessWidget {
  const _TurnFacts({required this.data});

  final TurnDetailData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final turn = data.turn;
    final (typeLabel, typeTone) = TurnLabels.type(turn.turnType);
    final count = data.entityCount;
    final period = [turn.gameDateStart, turn.gameDateEnd].nonNulls.join(' → ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TurnChip(turnNumber: turn.turnNumber),
            Text(
              '${data.civName}  ·  '
              '${count == 0 ? 'aucune mention' : '$count mention${count > 1 ? 's' : ''}'}',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            StatusSeal(label: typeLabel, tone: typeTone),
          ],
        ),
        if (period.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Période : $period',
              style: TextStyle(
                fontFamily: GrimoireFonts.serif,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: scheme.onSurfaceVariant,
                fontFeatures: GrimoireFonts.liningFigures,
              ),
            ),
          ),
      ],
    );
  }
}
