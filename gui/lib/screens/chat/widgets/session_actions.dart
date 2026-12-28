import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../providers/chat_sessions_provider.dart';
import '../chat_wording.dart';
import 'chat_dialogs.dart';

/// Asks for a name, creates the discussion and opens it.
Future<void> createSession(BuildContext context) async {
  final name = await askText(context,
      title: 'Nouvelle discussion', confirm: 'Créer', hint: 'Nom de la discussion');
  if (name == null || !context.mounted) return;
  String? id;
  await _change(context, (sessions) async => id = await sessions.createSession(name));
  if (id != null && context.mounted) context.go('/chat', extra: id);
}

/// Removes [tag] from a discussion.
Future<void> removeSessionTag(BuildContext context, String sessionId, String tag) =>
    _change(context, (sessions) => sessions.removeTag(sessionId, tag));

/// Applies [change] through the bot, then reloads the lists; says so when it fails.
///
/// WHY the container and not a WidgetRef: the row asking for the change may be gone
/// (drawer closed, row archived) by the time the bot answers.
Future<void> _change(
    BuildContext context, Future<void> Function(SessionsNotifier sessions) change) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await change(container.read(sessionsProvider));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(
        content: Text("Le bot n'a pas pu faire ce changement. Réessayez.")));
  }
  container
    ..invalidate(filteredSessionsProvider)
    ..invalidate(allSessionTagsProvider);
}

enum _Action { rename, tag, archive, duplicate, delete }

/// The ⋮ menu of a discussion, in the list and in the drawer.
///
/// E2E keys: `session-menu-<id>`, then `session-rename`, `session-tag`,
/// `session-archive`, `session-duplicate`, `session-delete`.
class SessionMenu extends StatelessWidget {
  const SessionMenu({super.key, required this.session});

  final ChatSessionPreview session;

  Future<void> _run(BuildContext context, _Action action) async {
    final id = session.sessionId;
    switch (action) {
      case _Action.rename:
        final current = ChatWording.sessionName(session.name);
        final name = await askText(context,
            title: 'Renommer la discussion', confirm: 'Renommer', initial: current);
        if (name == null || name == current || !context.mounted) return;
        await _change(context, (s) => s.renameSession(id, name));
      case _Action.tag:
        final tag = await askText(context,
            title: 'Ajouter un tag',
            confirm: 'Ajouter',
            hint: 'Nom de civilisation, important…');
        if (tag == null || !context.mounted) return;
        await _change(context, (s) => s.addTag(id, tag));
      case _Action.archive:
        await _change(context, (s) => s.toggleArchive(id, !session.archived));
      case _Action.duplicate:
        // The service answers null instead of throwing.
        await _change(context, (s) async {
          if (await s.duplicateSession(id) == null) throw StateError('not duplicated');
        });
      case _Action.delete:
        if (!await askConfirmation(context,
                title: 'Supprimer la discussion ?',
                text: '« ${ChatWording.sessionName(session.name)} » et ses messages '
                    'seront supprimés définitivement.',
                confirm: 'Supprimer',
                danger: true)) {
          return;
        }
        if (!context.mounted) return;
        await _change(context, (s) => s.deleteSession(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    PopupMenuItem<_Action> item(_Action action, String label) => PopupMenuItem(
        key: ValueKey('session-${action.name}'), value: action, child: Text(label));
    return PopupMenuButton<_Action>(
      key: ValueKey('session-menu-${session.sessionId}'),
      icon: const Icon(Icons.more_vert),
      iconSize: 19,
      iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
      tooltip: 'Actions sur la discussion',
      onSelected: (action) => _run(context, action),
      itemBuilder: (_) => [
        item(_Action.rename, 'Renommer'),
        item(_Action.tag, 'Ajouter un tag'),
        item(_Action.archive, session.archived ? 'Désarchiver' : 'Archiver'),
        item(_Action.duplicate, 'Dupliquer'),
        item(_Action.delete, 'Supprimer'),
      ],
    );
  }
}
