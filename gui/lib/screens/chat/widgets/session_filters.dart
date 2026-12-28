import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/chat_sessions_provider.dart';

/// Filters of the session list: current or archived, and by tag.
///
/// E2E keys: `sessions-current`, `sessions-archived`, `sessions-tag`.
class SessionFilters extends ConsumerWidget {
  const SessionFilters({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(sessionsFilterProvider);
    void set(SessionsFilterState next) =>
        ref.read(sessionsFilterProvider.notifier).state = next;

    // The selected tag may be carried by no session (filter set from a civ sheet, last
    // tagged session deleted): DropdownButton asserts that its value is one of the
    // items, so it is always listed.
    final tags = {
      ...?ref.watch(allSessionTagsProvider).valueOrNull,
      if (filter.selectedTag != null) filter.selectedTag!,
    };

    return Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment(
                value: false,
                label: Text('En cours', key: ValueKey('sessions-current'))),
            ButtonSegment(
                value: true,
                label: Text('Archivées', key: ValueKey('sessions-archived'))),
          ],
          selected: {filter.archived},
          onSelectionChanged: (s) => set(filter.copyWith(archived: s.first)),
        ),
        SizedBox(
          width: 260,
          child: DropdownButton<String?>(
            key: const ValueKey('sessions-tag'),
            // Expanded: a long tag is cut inside the box instead of pushing it wider.
            isExpanded: true,
            isDense: true,
            style: Theme.of(context).textTheme.bodyMedium,
            value: filter.selectedTag,
            items: [
              const DropdownMenuItem(value: null, child: Text('Tous les tags')),
              for (final tag in tags)
                DropdownMenuItem(
                    value: tag, child: Text(tag, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (tag) =>
                set(filter.copyWith(selectedTag: tag, clearTag: tag == null)),
          ),
        ),
      ],
    );
  }
}
