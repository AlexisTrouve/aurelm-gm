import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../providers/civilization_provider.dart';

/// "3 tours", "1 tour", "0 tour": [noun] takes an "s" above one, as in French.
String countOf(int n, String noun) => '$n $noun${n > 1 ? 's' : ''}';

/// One row of a civilization sheet list: a leading mark, a serif title, an optional
/// trailing widget, and free lines underneath, closed by a thin rule.
///
/// WHY shared: subjects, entities, turns, sessions and relations are all "a named
/// thing that opens its own sheet"; one row keeps them aligned with each other and
/// with the relation rows of the entity sheet.
class CivSheetRow extends StatelessWidget {
  const CivSheetRow({
    super.key,
    required this.title,
    this.leading,
    this.leadingWidth = 36,
    this.trailing,
    this.lines = const [],
    this.onTap,
  });

  final String title;
  final Widget? leading;

  /// Fixed, so titles line up whatever the leading widget's own width.
  final double leadingWidth;
  final Widget? trailing;
  final List<Widget> lines;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (leading != null)
                SizedBox(
                  width: leadingWidth,
                  child: Align(alignment: Alignment.topLeft, child: leading),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: GrimoireFonts.serif,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                        height: 1.25,
                        fontFeatures: GrimoireFonts.liningFigures,
                      ),
                    ),
                    ...lines,
                  ],
                ),
              ),
              if (trailing != null)
                Padding(padding: const EdgeInsets.only(left: 8), child: trailing),
            ],
          ),
        ),
      );
}

/// Round gold-rimmed glyph leading a row (same mark as the entity sheet's relations).
class RowMedallion extends StatelessWidget {
  const RowMedallion(this.icon, {super.key, this.tooltip});

  final IconData icon;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final medallion = Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: scheme.primaryContainer.withValues(alpha: 0.5),
        border: Border.all(color: scheme.outline),
      ),
      child: Icon(icon, size: 14, color: scheme.primary),
    );
    return tooltip == null ? medallion : Tooltip(message: tooltip!, child: medallion);
  }
}

/// Small muted text: row details, empty states, counters.
class MutedText extends StatelessWidget {
  const MutedText(this.text, {super.key, this.maxLines, this.italic = false});

  final String text;
  final int? maxLines;
  final bool italic;

  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          height: 1.4,
          fontStyle: italic ? FontStyle.italic : null,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
}

/// The loading / error / empty / filled states of a list section, worded once.
class CivAsyncList<T> extends StatelessWidget {
  const CivAsyncList({
    super.key,
    required this.value,
    required this.empty,
    required this.error,
    required this.builder,
  });

  final AsyncValue<List<T>> value;
  final String empty;
  final String error;
  final Widget Function(List<T> items) builder;

  @override
  Widget build(BuildContext context) => value.when(
        loading: () => const SizedBox(height: 24),
        error: (_, __) => _message(error),
        data: (items) => items.isEmpty ? _message(empty) : builder(items),
      );

  Widget _message(String text) =>
      Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: MutedText(text));
}

/// "Tout voir", trailing a section title.
class SeeAllButton extends StatelessWidget {
  const SeeAllButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
        // Default padding would make the title row twice as tall as its text.
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 30),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        child: const Text('Tout voir'),
      );
}

/// Opens the browser at [route] showing only [civId].
///
/// WHY the global filter: the browsers read [selectedCivProvider] and ignore the
/// civ held by their own filter state.
void openBrowserForCiv(BuildContext context, WidgetRef ref, String route, int civId) {
  ref.read(selectedCivProvider.notifier).state = civId;
  context.go(route);
}
