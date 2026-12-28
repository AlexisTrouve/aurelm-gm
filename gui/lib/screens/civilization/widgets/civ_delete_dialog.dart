import 'package:flutter/material.dart';

/// Asks three times before a civilization goes to the trash: it takes its turns,
/// entities, subjects, notes and relations with it, i.e. most of a database.
///
/// Returns true only when the GM went through every step and typed the exact name.
/// E2E keys: `civ-delete-1`, `civ-delete-2`, `civ-delete-name`, `civ-delete-3`.
Future<bool> confirmCivDeletion(BuildContext context, String civName) async {
  final first = await _ask(
    context,
    step: 1,
    title: 'Supprimer cette civilisation ?',
    body: 'Toutes les données de « $civName » partiront à la corbeille : '
        'tours, entités, intrigues, notes, relations.',
    action: 'Continuer',
  );
  if (!first || !context.mounted) return false;

  final second = await _ask(
    context,
    step: 2,
    title: 'Vraiment supprimer ?',
    body: '« $civName » disparaîtra de toutes les vues. '
        'Seule la corbeille (Paramètres) permettra de la restaurer.',
    action: 'Oui, supprimer',
  );
  if (!second || !context.mounted) return false;

  final typed = await showDialog<String>(
    context: context,
    builder: (_) => _TypeNameDialog(civName: civName),
  );
  if (typed == null) return false;
  if (typed.trim() == civName) return true;
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nom incorrect : suppression annulée')));
  }
  return false;
}

Future<bool> _ask(
  BuildContext context, {
  required int step,
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Annuler'),
        ),
        _DangerButton(
          key: ValueKey('civ-delete-$step'),
          label: action,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Last step; pops the typed text, or null when cancelled.
class _TypeNameDialog extends StatefulWidget {
  const _TypeNameDialog({required this.civName});

  final String civName;

  @override
  State<_TypeNameDialog> createState() => _TypeNameDialogState();
}

class _TypeNameDialogState extends State<_TypeNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Dernière confirmation'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tapez « ${widget.civName} » pour confirmer la suppression.'),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('civ-delete-name'),
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Nom de la civilisation'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          _DangerButton(
            key: const ValueKey('civ-delete-3'),
            label: 'Mettre à la corbeille',
            onPressed: () => Navigator.of(context).pop(_controller.text),
          ),
        ],
      );
}

class _DangerButton extends StatelessWidget {
  const _DangerButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton(
      style: FilledButton.styleFrom(
          backgroundColor: scheme.error, foregroundColor: scheme.onError),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}
