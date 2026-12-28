import 'package:drift/drift.dart';

import '../../models/custom_icon.dart';
import '../../models/map_overlay.dart';
import '../../models/place_kind.dart';
import '../database.dart';

/// Reads what the home map draws over its image.
///
/// WHY not `MapDao.watchCells`: the editor needs every cell of the grid, with its
/// metadata blob; a 200 x 150 world is 30 000 rows. Each query here returns only
/// the cells that carry something to draw, and only the columns drawn.
class MapOverlayRepository {
  const MapOverlayRepository(this._db);

  final AurelmDatabase _db;

  Stream<List<T>> _watch<T>(
    String sql,
    int mapId,
    Set<ResultSetImplementation> readsFrom,
    T Function(QueryRow) read,
  ) =>
      _db
          .customSelect(sql, variables: [Variable.withInt(mapId)], readsFrom: readsFrom)
          .watch()
          .map((rows) => rows.map(read).toList());

  /// Events with their turn number. The id comes from the joined turn, so a
  /// dangling `turn_id` reads as undated rather than as a dead link.
  Stream<List<MapEvent>> watchEvents(int mapId) => _watch(
        '''
        SELECT e.id, e.q, e.r, e.event_type, e.description,
               t.id AS turn_id, t.turn_number, c.name AS civ_name
        FROM map_cell_events e
        LEFT JOIN turn_turns t        ON t.id = e.turn_id
        LEFT JOIN civ_civilizations c ON c.id = t.civ_id
        WHERE e.map_id = ?
        ''',
        mapId,
        {_db.mapCellEvents, _db.turnTurns, _db.civCivilizations},
        (r) => MapEvent(
          id: r.read<int>('id'),
          q: r.read<int>('q'),
          r: r.read<int>('r'),
          type: r.read<String>('event_type'),
          description: r.read<String>('description'),
          turnId: r.readNullable<int>('turn_id'),
          turnNumber: r.readNullable<int>('turn_number'),
          civName: r.readNullable<String>('civ_name'),
        ),
      );

  /// Named cells. The GM can attach an entity to a cell in two ways: the cell's
  /// main entity (`map_cells.entity_id`) or a link (`map_cell_entities`, which can
  /// exist without a `map_cells` row). A link only makes a place when the entity IS
  /// a place: a person linked to a cell is not the name of that cell.
  /// Linked places come first: they win the label space on a crowded map.
  Stream<List<MapPlace>> watchPlaces(int mapId) => _watch(
        '''
        WITH linked AS (
          SELECT ce.q, ce.r, MIN(ce.entity_id) AS entity_id
          FROM map_cell_entities ce
          JOIN entity_entities e ON e.id = ce.entity_id
          WHERE ce.map_id = ?1 AND e.entity_type = 'place' AND e.disabled = 0
          GROUP BY ce.q, ce.r
        ), spots AS (
          SELECT q, r FROM map_cells
          WHERE map_id = ?1
            AND (entity_id IS NOT NULL OR TRIM(COALESCE(label, '')) <> '')
          UNION
          SELECT q, r FROM linked
        )
        SELECT s.q, s.r, e.id AS entity_id,
               COALESCE(NULLIF(TRIM(mc.label), ''), e.canonical_name) AS name,
               json_extract(mc.metadata, '\$.place_kind') AS place_kind,
               a.data AS icon
        FROM spots s
        LEFT JOIN map_cells mc ON mc.map_id = ?1 AND mc.q = s.q AND mc.r = s.r
        LEFT JOIN linked l     ON l.q = s.q AND l.r = s.r
        LEFT JOIN entity_entities e
               ON e.id = COALESCE(mc.entity_id, l.entity_id) AND e.disabled = 0
        LEFT JOIN map_assets a
               ON a.id = json_extract(mc.metadata, '\$.icon_asset_id')
        WHERE COALESCE(NULLIF(TRIM(mc.label), ''), e.canonical_name) IS NOT NULL
        ORDER BY e.id IS NULL, s.r, s.q
        ''',
        mapId,
        {_db.mapCells, _db.mapCellEntities, _db.entityEntities, _db.mapAssets},
        (r) => MapPlace(
          q: r.read<int>('q'),
          r: r.read<int>('r'),
          name: r.read<String>('name'),
          entityId: r.readNullable<int>('entity_id'),
          pickedKind: PlaceKind.parse(r.readNullable<String>('place_kind')),
          icon: switch (r.readNullable<Uint8List>('icon')) {
            null => null,
            final bytes => CustomIcon.decode(bytes),
          },
        ),
      );

  Stream<List<MapToken>> watchTokens(int mapId) => _watch(
        '''
        SELECT p.q, p.r, p.entity_id, e.canonical_name, a.data AS image
        FROM map_entity_pawns p
        JOIN entity_entities e ON e.id = p.entity_id AND e.disabled = 0
        LEFT JOIN map_assets a ON a.id = p.asset_id
        WHERE p.map_id = ?
        ORDER BY e.canonical_name
        ''',
        mapId,
        {_db.mapEntityPawns, _db.entityEntities, _db.mapAssets},
        (r) => MapToken(
          entityId: r.read<int>('entity_id'),
          q: r.read<int>('q'),
          r: r.read<int>('r'),
          name: r.read<String>('canonical_name'),
          image: r.readNullable<Uint8List>('image'),
        ),
      );

  Stream<List<TerritoryCell>> watchTerritories(int mapId) => _watch(
        '''
        SELECT q, r, controlling_civ_id FROM map_cells
        WHERE map_id = ? AND controlling_civ_id IS NOT NULL
        ''',
        mapId,
        {_db.mapCells},
        (r) => TerritoryCell(
          q: r.read<int>('q'),
          r: r.read<int>('r'),
          civId: r.read<int>('controlling_civ_id'),
        ),
      );
}
