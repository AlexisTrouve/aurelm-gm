import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/repositories/map_painting_repository.dart';
import '../models/map_background.dart';
import '../utils/map_image_path.dart';
import 'bot_provider.dart';
import 'database_provider.dart';

final mapPaintingRepositoryProvider = Provider<MapPaintingRepository?>((ref) {
  final db = ref.watch(databaseProvider);
  return db == null ? null : MapPaintingRepository(db);
});

/// The painting of one map, checked every 2 s while a screen shows it: the bot writes it
/// from its own process, which Drift cannot see.
final _paintingProvider = StreamProvider.autoDispose.family<
    ({MapPainting painting, String? file}), int>((ref, mapId) {
  final repository = ref.watch(mapPaintingRepositoryProvider);
  final dbPath = ref.watch(dbPathProvider);
  if (repository == null) return const Stream.empty();

  Future<({MapPainting painting, String? file})> read() async {
    final painting = await repository.read(mapId);
    final file = resolveMapImagePath(painting.imagePath, dbPath);
    // A lost file is a missing painting, which the bot makes again.
    return (painting: painting, file: file != null && File(file).existsSync() ? file : null);
  }

  Stream<({MapPainting painting, String? file})> watch() async* {
    yield await read();
    yield* Stream.periodic(const Duration(seconds: 2)).asyncMap((_) => read());
  }

  return watch().distinct();
});

/// The background to show for a map, and what to say about it.
final mapBackgroundProvider = Provider.autoDispose.family<MapBackground, MapRow>((ref, map) {
  final state = ref.watch(_paintingProvider(map.id)).valueOrNull;
  return MapBackground.of(
    ownImage: resolveMapImagePath(map.imagePath, ref.watch(dbPathProvider)),
    paintedImage: state?.file,
    painting: state?.painting,
    botRunning:
        (ref.watch(botHealthProvider).valueOrNull ?? false) || ref.watch(botStartingProvider),
  );
});
