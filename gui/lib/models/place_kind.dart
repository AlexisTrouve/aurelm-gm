/// What a named place is, hence its icon on the map.
///
/// WHERE it is kept: `map_cells.metadata`, key `place_kind`, as the enum's name. The
/// bot writes the same names (`PLACE_KINDS` in bot/map_places.py): keep them in step.
enum PlaceKind {
  city('Ville', ['ville', 'cite', 'capitale', 'metropole']),
  village('Village', ['village', 'hameau', 'bourg', 'bourgade', 'campement', 'camp']),
  fort('Fort', [
    'fort', 'forteresse', 'chateau', 'citadelle', 'bastion', 'donjon', 'tour', 'garnison',
  ]),
  port('Port', ['port', 'havre', 'rade', 'mouillage']),
  ruins('Ruines', ['ruine', 'vestige']),
  temple('Temple', ['temple', 'sanctuaire', 'autel', 'monastere', 'abbaye', 'cathedrale']),
  mine('Mine', ['mine', 'carriere']),
  mountain('Montagne', ['mont', 'montagne', 'pic', 'cime', 'sommet', 'volcan', 'massif']),
  forest('Forêt', ['foret', 'bois', 'bosquet', 'jungle']),
  river('Cours d’eau', ['riviere', 'fleuve', 'gue', 'torrent', 'cascade', 'lac', 'source']),

  /// Anything else: a neutral banner rather than a wrong guess.
  landmark('Autre lieu', []);

  const PlaceKind(this.label, this._words);

  final String label;

  /// Common nouns announcing this kind in a place name, unaccented and singular.
  final List<String> _words;

  String get iconName => 'place_$name';

  /// The kind picked by the GM or the agent; null when none was, or not a known one.
  static PlaceKind? parse(String? stored) => values.asNameMap()[stored];

  /// Reads the kind from the name: the first telling word wins, as French puts the
  /// noun first ("Fort des Cimes" is a fort, not a peak).
  static PlaceKind fromName(String name) {
    for (final raw in _unaccented(name).split(RegExp('[^a-z]+'))) {
      for (final kind in values) {
        if (kind._words.any((w) => raw == w || raw == '${w}s' || raw == '${w}x')) return kind;
      }
    }
    return landmark;
  }

  static String _unaccented(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ç', 'c');
}
