import 'package:flutter/material.dart';

/// One field the GM can protect from the pipeline.
class GmLockField {
  const GmLockField(this.key, this.label, {this.empty = false});

  /// Name stored in `gm_fields`.
  final String key;
  final String label;

  /// Nothing to protect yet: an empty field stays open for the pipeline to fill.
  final bool empty;
}

/// All the GM locks of a sheet behind a single toolbar button.
///
/// WHY: one padlock beside each field scattered the sheet with grey icons. The
/// button turns gold as soon as a field is locked and its tooltip names them, so
/// the state still reads at a glance.
/// HOW: [onLock]/[onUnlock] receive the field key; the caller confirms unlocking.
/// E2E keys: `gm-locks`, `gm-lock-<key>`.
class GmLockMenu extends StatelessWidget {
  const GmLockMenu({
    super.key,
    required this.fields,
    required this.locked,
    required this.onLock,
    required this.onUnlock,
  });

  final List<GmLockField> fields;
  final Set<String> locked;
  final ValueChanged<String> onLock;
  final ValueChanged<String> onUnlock;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final names = [for (final f in fields) if (locked.contains(f.key)) f.label.toLowerCase()];
    return PopupMenuButton<String>(
      key: const ValueKey('gm-locks'),
      tooltip: names.isEmpty
          ? "Verrous MJ (empêchent le pipeline d'écraser un champ)"
          : 'Verrous MJ : ${names.join(', ')}',
      onSelected: (key) => locked.contains(key) ? onUnlock(key) : onLock(key),
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 32,
          child: Text('Verrous MJ', style: TextStyle(color: scheme.primary, fontSize: 12)),
        ),
        for (final f in fields)
          PopupMenuItem<String>(
            key: ValueKey('gm-lock-${f.key}'),
            value: f.key,
            height: 40,
            enabled: !f.empty || locked.contains(f.key),
            child: Row(
              children: [
                Icon(
                  locked.contains(f.key) ? Icons.lock : Icons.lock_open,
                  size: 16,
                  color: locked.contains(f.key) ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Text(f.label),
                if (locked.contains(f.key))
                  Text('  verrouillé',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
      ],
      child: SizedBox.square(
        dimension: 36,
        child: Icon(
          names.isEmpty ? Icons.lock_open : Icons.lock,
          size: 18,
          color: names.isEmpty ? scheme.onSurfaceVariant : scheme.primary,
        ),
      ),
    );
  }
}
