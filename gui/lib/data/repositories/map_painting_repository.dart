import 'package:drift/drift.dart';

import '../database.dart';

/// What the base says of the background Aurelm paints for one map.
typedef MapPainting = ({
  /// Without cells there is nothing to paint from.
  bool hasCells,

  /// The last complete painting, as stored (relative to the database's folder).
  String? imagePath,

  /// 'painting', 'ready', 'failed', 'requested', or null when never painted.
  String? status,
});

/// The backgrounds painted by the bot (`map_paintings`, migration 047).
///
/// NOTE the table is not declared to Drift: the bot writes it from another process, so
/// Drift's change notifications could never cover it. Readers poll [read].
class MapPaintingRepository {
  MapPaintingRepository(this._db);

  final AurelmDatabase _db;

  Future<MapPainting> read(int mapId) async {
    final row = await _db.customSelect(
      'SELECT EXISTS (SELECT 1 FROM map_cells WHERE map_id = ?1) AS has_cells, '
      '(SELECT image_path FROM map_paintings WHERE map_id = ?1) AS image_path, '
      '(SELECT status FROM map_paintings WHERE map_id = ?1) AS status',
      variables: [Variable(mapId)],
    ).getSingle();
    return (
      hasCells: row.read<bool>('has_cells'),
      imagePath: row.readNullable<String>('image_path'),
      status: row.readNullable<String>('status'),
    );
  }

  /// Asks for a new try after a failure: the bot never repeats one by itself.
  Future<void> request(int mapId) => _db.customUpdate(
        "UPDATE map_paintings SET status = 'requested' WHERE map_id = ?",
        variables: [Variable(mapId)],
        updates: const {},
      );

  /// Gives up the GM's own image: the painted background takes its place. His file stays
  /// in the maps folder.
  Future<void> removeOwnImage(int mapId) => _db.customUpdate(
        'UPDATE map_maps SET image_path = NULL WHERE id = ?',
        variables: [Variable(mapId)],
        updates: {_db.mapMaps},
      );
}
