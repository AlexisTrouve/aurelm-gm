import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../data/database.dart';
import '../../../models/pending_sync.dart';
import '../../../providers/civ_alias_provider.dart';
import '../../../providers/civilization_provider.dart';
import '../../../providers/database_provider.dart';
import '../../../services/bot_config_service.dart';
import '../../../services/sync_service.dart';
import '../../../widgets/grimoire/grimoire.dart';
import '../../../widgets/sync_progress_dialog.dart';
import 'civ_sheet_parts.dart';
import 'civ_sync_report.dart';

/// The civilization's Discord channel: which one, change it, and look for turns
/// posted since the last import.
///
/// WHY a single line at rest: importing happens once per turn, reading the sheet
/// all the time; the report only unfolds after a check.
/// E2E keys: `civ-channel-edit`, `civ-channel-<id>`, `civ-channel-none`,
/// `civ-sync-check`, plus those of [CivSyncReport].
class CivDiscordSection extends ConsumerStatefulWidget {
  const CivDiscordSection({super.key, required this.civ});

  final CivRow civ;

  @override
  ConsumerState<CivDiscordSection> createState() => _CivDiscordSectionState();
}

class _CivDiscordSectionState extends ConsumerState<CivDiscordSection> {
  bool _loadingChannels = false;
  bool _checking = false;
  PendingSync? _pending;

  String? get _channelId {
    final id = widget.civ.discordChannelId;
    return id == null || id.isEmpty ? null : id;
  }

  String get _channelLabel {
    final civ = widget.civ;
    if (_channelId == null) return 'aucun salon lié';
    // The raw id means nothing to the GM: say it is linked, no more.
    if (civ.discordGuildName == null || civ.discordChannelName == null) return 'salon lié';
    return '#${civ.discordGuildName}/${civ.discordChannelName}';
  }

  void _say(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _pickChannel() async {
    setState(() => _loadingChannels = true);
    final channels = await BotConfigService.fetchDiscordChannels();
    if (!mounted) return;
    setState(() => _loadingChannels = false);
    if (channels == null || channels.isEmpty) {
      _say('Bot non connecté : impossible de charger les salons');
      return;
    }

    // Empty string = remove the link; null = dialog dismissed.
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Choisir un salon Discord'),
        children: [
          SimpleDialogOption(
            key: const ValueKey('civ-channel-none'),
            onPressed: () => Navigator.of(ctx).pop(''),
            child: const MutedText('Aucun (retirer le lien)'),
          ),
          for (final c in channels)
            SimpleDialogOption(
              key: ValueKey('civ-channel-${c['id']}'),
              onPressed: () => Navigator.of(ctx).pop(c['id'] as String),
              child: Text('#${c['guild_name']}/${c['name']}'),
            ),
        ],
      ),
    );
    if (picked == null) return;
    final channel = channels.where((c) => c['id'] == picked).firstOrNull;
    // The names are stored with the id so the sheet reads right with the bot off.
    await ref.read(databaseProvider)?.civilizationDao.updateCivChannel(
          widget.civ.id,
          channelId: picked.isEmpty ? null : picked,
          guildName: channel?['guild_name'] as String?,
          channelName: channel?['name'] as String?,
        );
    // A report on the previous channel must not offer imports for the new one.
    if (mounted) setState(() => _pending = null);
  }

  Future<void> _check() async {
    final channelId = _channelId;
    if (channelId == null) return;
    setState(() => _checking = true);
    final answer = await SyncService().channelPending(channelId);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _pending = answer == null ? null : PendingSync.fromJson(answer);
    });
    if (answer == null) _say('Bot injoignable : vérification impossible');
  }

  /// Records [author] as a GM account, by id (stable) and by name (what the
  /// pipeline falls back on), then checks again: turns are cut on GM messages.
  Future<void> _assignGm(PendingAuthor author) async {
    final dbPath = ref.read(dbPathProvider);
    if (dbPath == null) return;
    final config = await BotConfigService.load(dbPath);
    final known = config.gmAuthors
        .any((n) => author.name.toLowerCase().startsWith(n.toLowerCase()));
    await BotConfigService.save(
      dbPath,
      config.copyWith(
        gmDiscordIds: {...config.gmDiscordIds, author.id}.toList(),
        gmAuthors: [...config.gmAuthors, if (!known) author.name],
      ),
    );
    try {
      await http.post(Uri.parse('http://127.0.0.1:${config.botPort}/reload-config'));
    } catch (_) {
      // Bot gone meanwhile: the config is saved and read at its next start.
    }
    if (mounted) await _check();
  }

  /// Imports the pending turns at [indices], or all of them.
  Future<void> _import({List<int>? indices}) async {
    final channelId = _channelId;
    if (channelId == null) return;
    final label = indices == null
        ? 'Import de tous les tours'
        : 'Import de ${countOf(indices.length, 'tour')}';
    // Blocking dialog: true on success, the error text on failure.
    final result = await showSyncProgressDialog(
      context,
      title: label,
      syncAction: () => SyncService().syncChannel(channelId, turnIndices: indices),
    );
    if (!mounted) return;
    if (result == true) _say('$label : terminé');
    if (result is String) _say('Erreur : $result');

    // The pipeline wrote through its own connection, even when it failed midway:
    // tell Drift, then re-read what is not a Drift stream.
    final db = ref.read(databaseProvider);
    db?.markTablesUpdated(db.allTables);
    ref.invalidate(civRelationsProvider(widget.civ.id));
    ref.invalidate(civAliasesProvider(widget.civ.id));
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending = _pending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.forum_outlined, size: 16, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Discord : $_channelLabel',
                  style: TextStyle(color: scheme.onSurfaceVariant)),
            ),
            _busyOr(
              _loadingChannels,
              SheetAction(
                key: const ValueKey('civ-channel-edit'),
                icon: Icons.edit_outlined,
                tooltip: 'Changer de salon Discord',
                onPressed: _pickChannel,
              ),
            ),
            if (_channelId != null)
              _busyOr(
                _checking,
                SheetAction(
                  key: const ValueKey('civ-sync-check'),
                  icon: Icons.sync,
                  tooltip: 'Chercher de nouveaux messages',
                  onPressed: _check,
                ),
              ),
          ],
        ),
        if (pending != null)
          CivSyncReport(
            pending: pending,
            onAssignGm: _assignGm,
            onImportTurn: (i) => _import(indices: [i]),
            onImportAll: _import,
          ),
      ],
    );
  }

  /// [action], or a spinner of the same size while [busy].
  Widget _busyOr(bool busy, Widget action) => busy
      ? const SizedBox.square(
          dimension: 36,
          child: Padding(
            padding: EdgeInsets.all(10),
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        )
      : action;
}
