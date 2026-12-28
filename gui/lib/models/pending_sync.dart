/// A Discord account seen in the pending messages of a channel.
typedef PendingAuthor = ({String id, String name, bool isGm});

/// A turn the bot would build from the pending messages. Its position in the list
/// is the index the import endpoint expects.
typedef PendingTurn = ({bool isGm, String author, int messageCount, String preview});

/// What a Discord channel holds that is not in the database yet, as answered by
/// the bot's `/discord/channels/<id>/pending`.
class PendingSync {
  final int newMessages;
  final int gmTurns;
  final int playerTurns;
  final List<PendingAuthor> authors;
  final List<PendingTurn> turns;

  const PendingSync({
    required this.newMessages,
    required this.gmTurns,
    required this.playerTurns,
    required this.authors,
    required this.turns,
  });

  factory PendingSync.fromJson(Map<String, dynamic> json) => PendingSync(
        newMessages: json['new_messages'] as int? ?? 0,
        gmTurns: json['gm_turns'] as int? ?? 0,
        playerTurns: json['player_turns'] as int? ?? 0,
        authors: [
          for (final a in (json['authors'] as List? ?? []).cast<Map<String, dynamic>>())
            (
              id: a['id'] as String,
              name: a['name'] as String? ?? '?',
              isGm: a['is_gm'] == true,
            ),
        ],
        turns: [
          for (final t in (json['turns'] as List? ?? []).cast<Map<String, dynamic>>())
            (
              isGm: t['type'] == 'MJ',
              author: '${t['author']}',
              messageCount: t['messages'] as int? ?? 0,
              preview: t['preview'] as String? ?? '',
            ),
        ],
      );

  /// Messages wait but none comes from a known GM: no turn can be detected until
  /// the GM's account is designated.
  bool get needsGmAuthor => gmTurns == 0 && newMessages > 0;
}
