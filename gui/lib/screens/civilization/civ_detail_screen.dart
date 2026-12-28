import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/civ_with_stats.dart';
import '../../providers/civilization_provider.dart';
import '../../widgets/common/entity_type_icon.dart';
import '../../widgets/common/error_view.dart';
import '../../widgets/common/loading_indicator.dart';
import '../../widgets/common/move_to_trash.dart';
import '../../widgets/common/sheet_host.dart';
import '../../widgets/grimoire/grimoire.dart';
import '../entities/widgets/notes_menu_button.dart' show NoteAttachment;
import '../entities/widgets/notes_section.dart';
import 'widgets/civ_aliases_section.dart';
import 'widgets/civ_brief_section.dart';
import 'widgets/civ_delete_dialog.dart';
import 'widgets/civ_discord_section.dart';
import 'widgets/civ_entities_section.dart';
import 'widgets/civ_relations_section.dart';
import 'widgets/civ_sessions_section.dart';
import 'widgets/civ_sheet_parts.dart';
import 'widgets/civ_subjects_section.dart';
import 'widgets/civ_turns_section.dart';

/// Civilization sheet, laid out for the shell's 440–640 px parchment panel, on the
/// model of the entity sheet: engraved name, then the essentials (counts, player,
/// Discord channel, recent history, other names), relations, subjects, entities,
/// turns, conversations and notes.
///
/// E2E keys: `civ-back`, `civ-relations`, `civ-delete`, plus each section's own.
class CivDetailScreen extends ConsumerWidget {
  final int civId;

  const CivDetailScreen({super.key, required this.civId});

  /// Back to whatever the sheet was opened over (home, dashboard, another sheet).
  /// The map home is only the target when the sheet was reached without a push.
  void _close(BuildContext context) => closeSheet(context, fallback: '/');

  /// Through the trash, never a direct delete: a civilization takes most of the DB
  /// with it, so it must be restorable.
  Future<void> _delete(BuildContext context, String name) async {
    if (!await confirmCivDeletion(context, name) || !context.mounted) return;
    final moved = await moveToTrash(context, table: 'civ_civilizations', id: civId);
    if (moved && context.mounted) _close(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(civDetailProvider(civId)).when(
            loading: () => const Scaffold(body: LoadingIndicator()),
            error: (e, _) => Scaffold(body: ErrorView(message: e.toString())),
            data: (details) => SelectionArea(
              child: Scaffold(
                body: Column(
                  children: details == null
                      ? [
                          SheetHeader(
                            title: 'Civilisation introuvable',
                            leading: _backButton(context),
                          ),
                        ]
                      : [
                          _header(context, details.civ.name),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                              child: _body(context, details),
                            ),
                          ),
                        ],
                ),
              ),
            ),
          );

  Widget _backButton(BuildContext context) => SheetAction(
        key: const ValueKey('civ-back'),
        icon: Icons.arrow_back,
        tooltip: 'Fermer la fiche',
        onPressed: () => _close(context),
      );

  Widget _header(BuildContext context, String name) => SheetHeader(
        title: name,
        emblem: EntityTypeIcon.iconFor('civilization'),
        leading: _backButton(context),
        actions: [
          SheetAction(
            key: const ValueKey('civ-relations'),
            icon: Icons.hub_outlined,
            tooltip: 'Voir ses relations dans le graphe des factions',
            onPressed: () => context.push(
              '/civs/relations',
              extra: <String, dynamic>{'focusCivId': civId},
            ),
          ),
          SheetAction(
            key: const ValueKey('civ-delete'),
            icon: Icons.delete_outline,
            tooltip: 'Supprimer cette civilisation',
            onPressed: () => _delete(context, name),
          ),
        ],
      );

  Widget _body(BuildContext context, CivWithStats details) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    final civ = details.civ;
    const gap = SizedBox(height: 20);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Civilisation  ·  ${countOf(details.turnCount, 'tour')}  ·  '
          '${countOf(details.entityCount, 'entité')}',
          style: muted,
        ),
        if (civ.playerName != null) ...[
          const SizedBox(height: 4),
          Text('Joueur : ${civ.playerName}', style: muted),
        ],
        CivDiscordSection(civ: civ),
        // Carries its own title and top gap: absent until a turn is summarized.
        CivBriefSection(civId: civId),
        gap,
        CivAliasesSection(civId: civId),
        gap,
        CivRelationsSection(civId: civId),
        gap,
        CivSubjectsSection(civId: civId),
        gap,
        CivEntitiesSection(civId: civId),
        gap,
        CivTurnsSection(civId: civId),
        gap,
        CivSessionsSection(civName: civ.name),
        const SizedBox(height: 16),
        OrnateDivider(color: scheme.primary),
        const SizedBox(height: 4),
        NotesSection(attachment: NoteAttachment.civ, attachmentId: civId),
      ],
    );
  }
}
