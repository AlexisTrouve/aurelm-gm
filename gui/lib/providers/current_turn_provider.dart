import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/turn_with_entities.dart';
import 'civilization_provider.dart';
import 'database_provider.dart';

/// The game turn the GM is currently looking at, picked on the shell's turn ribbon.
///
/// WHAT: a turn NUMBER (the shared chronology across civs), or null for "the
/// present" — the latest state, which is what every screen showed before the
/// ribbon existed.
/// WHY a global provider: the ribbon lives in the shell, the consumers (map layer,
/// detail panels, future "as of turn N" views) live in screens; this is the single
/// contract between them. Screens `ref.watch(currentTurnProvider)` and filter
/// themselves — the shell never reaches into a screen.
final currentTurnProvider = StateProvider<int?>((ref) => null);

/// Stops of the turn ribbon: distinct turn numbers in the base, ascending,
/// narrowed to the globally selected civ when one is set.
final ribbonTurnsProvider = StreamProvider<List<int>>((ref) {
  final db = ref.watch(databaseProvider);
  if (db == null) return Stream.value(const []);
  final civId = ref.watch(selectedCivProvider);
  return db.turnDao.watchTurnNumbers(civId: civId);
});

/// The few latest turns across all civs — the "derniers tours" of the home page.
final recentTurnsProvider = StreamProvider<List<TurnWithEntities>>((ref) {
  final db = ref.watch(databaseProvider);
  if (db == null) return Stream.value(const []);
  return db.turnDao.watchTimeline(limit: 6);
});
