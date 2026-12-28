/// French wording for the stored English/ASCII vocabularies of the pipeline.
///
/// WHY here and not in the DB: `entity_type`, `relation_type` and tags are keys the
/// pipeline matches on; only their display is French. Values outside the known
/// vocabularies (another corpus, a newer pipeline) are shown as stored, with
/// separators turned into spaces.
abstract final class DomainLabels {
  static String entityType(String type) => _entityTypes[type] ?? _plain(type);

  static String tag(String tag) => _tags[tag] ?? _plain(tag);

  /// What the OTHER entity is to the one whose sheet is open.
  ///
  /// [outgoing] = the open entity is the relation's source. Naming the other side's
  /// role (rather than translating the verb) keeps the direction readable when the
  /// label sits after the name: "Mirelune — S'y trouve".
  static String relationRole(String type, {required bool outgoing}) {
    final roles = _relationRoles[type];
    if (roles == null) return _plain(type);
    return outgoing ? roles.$1 : roles.$2;
  }

  static String _plain(String key) => key.replaceAll(RegExp('[_-]'), ' ');

  static const _entityTypes = {
    'person': 'Personnage',
    'place': 'Lieu',
    'technology': 'Technologie',
    'institution': 'Institution',
    'resource': 'Ressource',
    'creature': 'Créature',
    'event': 'Événement',
    'civilization': 'Civilisation',
    'caste': 'Caste',
    'belief': 'Croyance',
    'group': 'Groupe',
    'object': 'Objet',
  };

  // Only the tags whose stored form lost its accents.
  static const _tags = {
    'economique': 'économique',
    'emergent': 'émergent',
    'legendaire': 'légendaire',
  };

  // (role of the target, role of the source)
  static const _relationRoles = {
    'located_in': ("Lieu d'implantation", "S'y trouve"),
    'member_of': ("Groupe d'appartenance", 'En est membre'),
    'part_of': ('Ensemble parent', 'En fait partie'),
    'allied_with': ('Alliance', 'Alliance'),
    'enemy_of': ('Hostilité', 'Hostilité'),
    'controls': ('Sous son contrôle', 'Exerce le contrôle'),
    'trades_with': ('Partenaire commercial', 'Partenaire commercial'),
    'produces': ('Production', 'Producteur'),
    'worships': ('Objet de culte', 'Lui voue un culte'),
    'created_by': ('Créateur', 'Création'),
    'parent-de': ('Enfant', 'Parent'),
    'enfant-de': ('Parent', 'Enfant'),
    'marié-à': ('Mariage', 'Mariage'),
    'amant-de': ('Liaison', 'Liaison'),
    'aime': ('Objet de son amour', 'Lui porte son amour'),
    'mentor-de': ('Apprenti', 'Mentor'),
    'apprenti-de': ('Mentor', 'Apprenti'),
    'héritier-de': ('Transmet à', 'Héritier de'),
    'même-peuple': ('Même peuple', 'Même peuple'),
    'observe': ('Sous son regard', "L'observe"),
    'ami-de': ('Amitié', 'Amitié'),
    'ennemi-de': ('Inimitié', 'Inimitié'),
  };
}
