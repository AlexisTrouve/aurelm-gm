import 'dart:convert';

import '../../../data/database.dart';
import '../../../widgets/grimoire/grimoire.dart';

/// Reads the pipeline's text columns of a turn as what they hold.
///
/// WHY here: `thematic_tags` and `strategy_tags` are JSON arrays kept as text, and
/// both the sheet and its edit form need them decoded the same way.
extension TurnFields on TurnRow {
  List<String> get themes => _decodeList(thematicTags) ?? const [];

  /// The player's intent in prose. Earlier versions of the edit form stored a tag
  /// list in this column: such a value counts as [orientations], not as prose.
  String? get strategyText {
    final raw = playerStrategy;
    return raw == null || raw.isEmpty || _decodeList(raw) != null ? null : raw;
  }

  List<String> get orientations =>
      {...?_decodeList(strategyTags), ...?_decodeList(playerStrategy)}.toList();
}

/// Null when [raw] is not a JSON list.
List<String>? _decodeList(String? raw) {
  if (raw == null || !raw.startsWith('[')) return null;
  try {
    return List<String>.from(jsonDecode(raw) as List);
  } on FormatException {
    return null;
  }
}

/// French wording of the turn vocabularies; the pipeline stores them unaccented.
abstract final class TurnLabels {
  /// Strategy vocabulary (STRATEGY_TAGS in the pipeline's turn_preanalysis.py).
  static const orientations = [
    'expansion', 'diplomatie', 'defense', 'economie',
    'culture', 'exploration', 'militaire', 'religieux',
  ];

  static const _words = {
    'defense': 'défense',
    'economie': 'économie',
    'decouverte': 'découverte',
    'paleolithique': 'paléolithique',
    'mesolithique': 'mésolithique',
    'neolithique': 'néolithique',
    'age-du-bronze': 'âge du bronze',
    'age-du-fer': 'âge du fer',
    'antiquite': 'antiquité',
    'moyen-age': 'Moyen Âge',
    'pre-industriel': 'préindustriel',
    'realiste': 'réaliste',
    'low-fantasy': 'fantastique discret',
    'balanced-fantasy': 'fantastique présent',
    'high-fantasy': 'fantastique central',
    'epic-fantasy': 'fantastique omniprésent',
  };

  /// Unknown values are shown as stored, separators turned into spaces.
  static String word(String key) => _words[key] ?? key.replaceAll(RegExp('[_-]'), ' ');

  static (String, SealTone) type(String type) => switch (type) {
        'standard' => ('Tour ordinaire', SealTone.neutral),
        'event' => ('Événement', SealTone.active),
        'first_contact' => ('Premier contact', SealTone.info),
        'crisis' => ('Crise', SealTone.danger),
        _ => (word(type), SealTone.neutral),
      };
}
