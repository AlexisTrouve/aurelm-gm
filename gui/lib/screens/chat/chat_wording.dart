/// French wording for the keys the bot sends: tools, effort levels, default name.
///
/// An unknown key is shown as received, so a tool added to the bot later still
/// appears (under its technical name) without a GUI release.
abstract final class ChatWording {
  /// Name the app itself gives to a conversation started without one.
  static const _untitled = 'New Session';

  static String sessionName(String name) =>
      name.isEmpty || name == _untitled ? 'Nouvelle discussion' : name;

  static String tool(String name) => _tools[name] ?? name;

  static String effort(String level) => _efforts[level] ?? level;

  static const _efforts = {
    'low': 'faible',
    'medium': 'moyen',
    'high': 'élevé',
    'xhigh': 'très élevé',
    'max': 'maximal',
  };

  static const _tools = {
    'listCivs': 'Liste des civilisations',
    'getCivState': "État d'une civilisation",
    'getTurnDetail': "Lecture d'un tour",
    'searchLore': 'Recherche dans le lore',
    'getEntityDetail': "Fiche d'une entité",
    'sanityCheck': 'Vérification de cohérence',
    'timeline': 'Chronologie',
    'compareCivs': 'Comparaison de civilisations',
    'searchTurnContent': 'Recherche dans les tours',
    'getStructuredFacts': 'Faits établis',
    'listSubjects': 'Liste des intrigues',
    'getSubjectDetail': "Fiche d'une intrigue",
    'getNotes': 'Notes',
    'getFavorites': 'Favoris',
    'getCivRelations': 'Relations entre civilisations',
    'getMaps': 'Liste des cartes',
    'getMapOverview': "Vue d'ensemble de la carte",
    'getCell': "Lecture d'une case",
    'getCellHistory': "Histoire d'une case",
    'getTerritory': 'Territoire',
    'findEntityOnMap': 'Recherche sur la carte',
    'groundCivTerrain': "Terrain d'une civilisation",
    'discoverAround': 'Exploration des alentours',
    'proposeSpawnPositions': 'Emplacements de départ',
    'foundSettlement': "Fondation d'une colonie",
    'findNearest': 'Recherche du plus proche',
    'whatIsBetween': 'Ce qui sépare deux lieux',
    'recordEvent': "Ajout d'un événement",
    'annotate': 'Annotation de la carte',
    'expandTerritory': 'Extension de territoire',
    'cedeTerritory': 'Cession de territoire',
    'moveEntity': "Déplacement d'une entité",
    'deepExplore': 'Exploration approfondie',
    'discoverMemory': 'Recherche en mémoire',
    'editMemory': 'Mise à jour de la mémoire',
    'createData': 'Création de données',
    'updateData': 'Modification de données',
    'deleteData': 'Mise à la corbeille',
    'listTrash': 'Contenu de la corbeille',
    'restoreData': 'Restauration de données',
  };
}
