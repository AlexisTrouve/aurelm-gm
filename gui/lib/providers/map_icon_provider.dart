import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/map_icon_repository.dart';
import '../models/custom_icon.dart';
import 'database_provider.dart';

final mapIconRepositoryProvider = Provider<MapIconRepository?>((ref) {
  final db = ref.watch(databaseProvider);
  return db == null ? null : MapIconRepository(db);
});

/// The GM's replacements of the built-in map icons, by icon name.
final customMapIconsProvider = StreamProvider<Map<String, CustomIcon>>(
    (ref) => ref.watch(mapIconRepositoryProvider)?.watch() ?? const Stream.empty());
