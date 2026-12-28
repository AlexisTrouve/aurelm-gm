import 'package:drift/drift.dart';

import '../../models/custom_icon.dart';
import '../database.dart';

/// The built-in map icons replaced by the GM (`map_icon_overrides`, migration 046).
///
/// NOTE the table is not declared to Drift: it has two columns and three queries. Its
/// writes are announced as changes of the asset library, which [watch] listens to.
class MapIconRepository {
  MapIconRepository(this._db);

  final AurelmDatabase _db;

  /// Replacements by icon name (`battle`, `place_fort`...).
  Stream<Map<String, CustomIcon>> watch() => _db
      .customSelect(
        'SELECT o.icon, a.data FROM map_icon_overrides o JOIN map_assets a ON a.id = o.asset_id',
        readsFrom: {_db.mapAssets},
      )
      .watch()
      .map((rows) => {
            for (final r in rows)
              r.read<String>('icon'): CustomIcon.decode(r.read<Uint8List>('data')),
          });

  Future<void> replace(String icon, int assetId) => _db.customInsert(
        'INSERT INTO map_icon_overrides (icon, asset_id) VALUES (?1, ?2) '
        'ON CONFLICT (icon) DO UPDATE SET asset_id = ?2',
        variables: [Variable(icon), Variable(assetId)],
        updates: {_db.mapAssets},
      );

  Future<void> restore(String icon) => _db.customUpdate(
        'DELETE FROM map_icon_overrides WHERE icon = ?',
        variables: [Variable(icon)],
        updates: {_db.mapAssets},
      );
}
