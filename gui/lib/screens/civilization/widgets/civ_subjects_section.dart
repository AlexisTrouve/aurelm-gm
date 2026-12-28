import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/labels/domain_labels.dart';
import '../../../models/subject_with_details.dart';
import '../../../providers/favorites_provider.dart';
import '../../../providers/subject_provider.dart';
import '../../../widgets/grimoire/grimoire.dart';
import 'civ_sheet_parts.dart';

/// The five latest threads between GM and player, with the open/resolved counts.
///
/// WHY not the browser's tile: its one-line row of chips needs a wide page, and it
/// repeats the civilization's name, already the sheet's title.
/// E2E keys: `civ-subjects-all`, `civ-subject-<id>`, `civ-subject-fav-<id>`.
class CivSubjectsSection extends ConsumerWidget {
  const CivSubjectsSection({super.key, required this.civId});

  final int civId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(subjectStatsProvider(civId)).valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrimoireSectionTitle(
          'Intrigues',
          trailing: SeeAllButton(
            key: const ValueKey('civ-subjects-all'),
            onPressed: () => openBrowserForCiv(context, ref, '/subjects', civId),
          ),
        ),
        if (stats != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: MutedText('${countOf(stats['open'] ?? 0, 'ouverte')}  ·  '
                '${countOf(stats['resolved'] ?? 0, 'résolue')}'),
          ),
        CivAsyncList(
          value: ref.watch(civRecentSubjectsProvider(civId)),
          empty: 'Aucune intrigue pour cette civilisation',
          error: 'Intrigues illisibles',
          builder: (subjects) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in subjects)
                _SubjectRow(key: ValueKey('civ-subject-${s.subject.id}'), details: s),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubjectRow extends ConsumerWidget {
  const _SubjectRow({super.key, required this.details});

  final SubjectWithDetails details;

  static const _categories = {
    'choice': 'Choix',
    'question': 'Question',
    'initiative': 'Initiative',
    'request': 'Demande',
  };

  static const _statuses = {
    'open': ('Ouverte', SealTone.active),
    'resolved': ('Résolue', SealTone.success),
    'superseded': ('Remplacée', SealTone.neutral),
    'abandoned': ('Abandonnée', SealTone.danger),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = details.subject;
    final fromGm = s.direction == 'mj_to_pj';
    final favorite = ref.watch(favoritesProvider).contains('subject_${s.id}');
    final tags = s.tags.isEmpty ? const <String>[] : (jsonDecode(s.tags) as List).cast<String>();
    final resolution = s.status == 'resolved' ? details.bestResolution : null;
    final (status, tone) = _statuses[s.status] ?? (s.status, SealTone.neutral);
    final options =
        details.options.map((o) => '${o.optionNumber}. ${o.label}').join('  ·  ');

    return CivSheetRow(
      title: s.title,
      leading: RowMedallion(
        fromGm ? Icons.east : Icons.west,
        tooltip: fromGm ? 'Du MJ au joueur' : 'Du joueur au MJ',
      ),
      trailing: SheetAction(
        key: ValueKey('civ-subject-fav-${s.id}'),
        icon: favorite ? Icons.star : Icons.star_border,
        activeColor: favorite ? Theme.of(context).colorScheme.primary : null,
        tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
        onPressed: () =>
            ref.read(favoritesProvider.notifier).toggle('subject', s.id, s.civId),
      ),
      lines: [
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MutedText('T${details.sourceTurnNumber}  ·  ${_categories[s.category] ?? s.category}'),
            StatusSeal(
              // How sure the pipeline is that the thread was settled.
              label: resolution == null
                  ? status
                  : '$status · fiable à ${(resolution.confidence * 100).round()} %',
              tone: tone,
            ),
            for (final t in tags) InkTag(DomainLabels.tag(t)),
          ],
        ),
        if (options.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: MutedText(options, maxLines: 1, italic: true),
          ),
        if (resolution != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: MutedText(resolution.resolutionText, maxLines: 2),
          ),
      ],
      onTap: () => context.push('/subjects/${s.id}'),
    );
  }
}
