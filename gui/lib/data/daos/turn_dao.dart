import 'dart:convert';

import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/civilizations.dart';
import '../tables/turns.dart';
import '../tables/entities.dart';
import '../tables/mentions.dart';
import '../../models/turn_with_entities.dart';

part 'turn_dao.g.dart';

/// A turn to pick from a list. Numbers are per civ, hence the civ alongside.
typedef TurnChoice = ({int id, int number, int civId, String civName});

@DriftAccessor(
    tables: [TurnTurns, TurnSegments, CivCivilizations, EntityMentions, EntityEntities])
class TurnDao extends DatabaseAccessor<AurelmDatabase> with _$TurnDaoMixin {
  TurnDao(super.db);

  Stream<List<TurnWithEntities>> watchTimeline({
    int? civId,
    String? turnType,
    String? selectedTag,
    int? fromTurn,
    int? toTurn,
    int limit = 100,
  }) {
    var query = select(turnTurns).join([
      innerJoin(
          civCivilizations, civCivilizations.id.equalsExp(turnTurns.civId)),
    ]);

    if (civId != null) {
      query.where(turnTurns.civId.equals(civId));
    }
    if (turnType != null) {
      query.where(turnTurns.turnType.equals(turnType));
    }
    // Tag filter: thematic_tags is a JSON array string — LIKE match on the tag value
    if (selectedTag != null) {
      query.where(turnTurns.thematicTags.like('%"$selectedTag"%'));
    }
    // Turn number range filter (inclusive bounds)
    if (fromTurn != null) {
      query.where(turnTurns.turnNumber.isBiggerOrEqualValue(fromTurn));
    }
    if (toTurn != null) {
      query.where(turnTurns.turnNumber.isSmallerOrEqualValue(toTurn));
    }

    query
      ..orderBy([OrderingTerm.desc(turnTurns.turnNumber)])
      ..limit(limit);

    return query.watch().asyncMap((rows) async {
      final results = <TurnWithEntities>[];
      for (final row in rows) {
        final turn = row.readTable(turnTurns);
        final civ = row.readTable(civCivilizations);

        // Fetch all turn metadata in parallel for performance
        final gmCount = _countMentionsBySource(turn.id, 'gm');
        final pjCount = _countMentionsBySource(turn.id, 'pj');
        final segTypes = _segmentTypesForTurn(turn.id);
        final hasPj = _hasPjSegments(turn.id);
        final resolved = await Future.wait([gmCount, pjCount, segTypes, hasPj]);

        final gm = resolved[0] as int;
        final pj = resolved[1] as int;
        final segs = resolved[2] as List<String>;
        final pjContent = resolved[3] as bool;

        results.add(TurnWithEntities(
          turn: turn,
          civName: civ.name,
          entityCount: gm + pj,
          gmEntityCount: gm,
          pjEntityCount: pj,
          segmentTypes: segs,
          hasPjContent: pjContent,
        ));
      }
      return results;
    });
  }

  Future<int> _countMentionsForTurn(int turnId) async {
    final countExpr = entityMentions.id.count();
    final row = await (selectOnly(entityMentions)
          ..addColumns([countExpr])
          ..where(entityMentions.turnId.equals(turnId)))
        .getSingle();
    return row.read(countExpr) ?? 0;
  }

  /// Counts mentions by source ('gm' or 'pj') for a given turn.
  Future<int> _countMentionsBySource(int turnId, String source) async {
    final countExpr = entityMentions.id.count();
    final row = await (selectOnly(entityMentions)
          ..addColumns([countExpr])
          ..where(entityMentions.turnId.equals(turnId) &
              entityMentions.source.equals(source)))
        .getSingle();
    return row.read(countExpr) ?? 0;
  }

  /// Returns true if the turn has at least one segment with source='pj'.
  Future<bool> _hasPjSegments(int turnId) async {
    final result = await (select(turnSegments)
          ..where((s) => s.turnId.equals(turnId) & s.source.equals('pj'))
          ..limit(1))
        .get();
    return result.isNotEmpty;
  }

  Future<List<String>> _segmentTypesForTurn(int turnId) async {
    final segs = await (select(turnSegments)
          ..where((t) => t.turnId.equals(turnId))
          ..orderBy([(t) => OrderingTerm.asc(t.segmentOrder)]))
        .get();
    return segs.map((s) => s.segmentType).toSet().toList();
  }

  Stream<TurnRow?> watchTurn(int turnId) {
    return (select(turnTurns)..where((t) => t.id.equals(turnId)))
        .watchSingleOrNull();
  }

  Stream<List<SegmentRow>> watchSegments(int turnId) {
    return (select(turnSegments)
          ..where((t) => t.turnId.equals(turnId))
          ..orderBy([(t) => OrderingTerm.asc(t.segmentOrder)]))
        .watch();
  }

  /// Distinct turn numbers, ascending — the stops of the shell's turn ribbon.
  ///
  /// WHY numbers and not turn rows: turns are stored per civ (civ A's T3 and civ B's
  /// T3 are two rows), but the ribbon is the game's shared chronology, so one stop
  /// per number. [civId] narrows it to one civ when the global civ filter is set.
  /// customSelect + readsFrom so a pipeline run adding turns refreshes the ribbon.
  Stream<List<int>> watchTurnNumbers({int? civId}) {
    return customSelect(
      'SELECT DISTINCT turn_number FROM turn_turns '
      '${civId != null ? 'WHERE civ_id = ? ' : ''}'
      'ORDER BY turn_number',
      variables: [if (civId != null) Variable.withInt(civId)],
      readsFrom: {turnTurns},
    ).watch().map((rows) => [for (final r in rows) r.read<int>('turn_number')]);
  }

  /// Every turn as a pickable choice, latest first.
  Future<List<TurnChoice>> listTurnChoices() async {
    final rows = await (select(turnTurns).join([
      innerJoin(civCivilizations, civCivilizations.id.equalsExp(turnTurns.civId)),
    ])
          ..orderBy([
            OrderingTerm.desc(turnTurns.turnNumber),
            OrderingTerm.asc(civCivilizations.name),
          ]))
        .get();
    return [
      for (final row in rows)
        (
          id: row.readTable(turnTurns).id,
          number: row.readTable(turnTurns).turnNumber,
          civId: row.readTable(civCivilizations).id,
          civName: row.readTable(civCivilizations).name,
        ),
    ];
  }

  Future<TurnRow?> getTurnByCivAndNumber(int civId, int turnNumber) {
    return (select(turnTurns)
          ..where(
              (t) => t.civId.equals(civId) & t.turnNumber.equals(turnNumber)))
        .getSingleOrNull();
  }

  /// Enriched turn for detail page: turn + civ name + all segments.
  Stream<TurnDetailData?> watchTurnDetail(int turnId) {
    return (select(turnTurns).join([
      innerJoin(civCivilizations,
          civCivilizations.id.equalsExp(turnTurns.civId)),
    ])
          ..where(turnTurns.id.equals(turnId)))
        .watchSingleOrNull()
        .asyncMap((row) async {
      if (row == null) return null;

      final turn = row.readTable(turnTurns);
      final civ = row.readTable(civCivilizations);

      final segments = await (select(turnSegments)
            ..where((s) => s.turnId.equals(turnId))
            ..orderBy([(s) => OrderingTerm.asc(s.segmentOrder)]))
          .get();

      final mentionCount = await _countMentionsForTurn(turnId);

      return TurnDetailData(
        turn: turn,
        civName: civ.name,
        segments: segments,
        entityCount: mentionCount,
      );
    });
  }

  // ---------------------------------------------------------------------------
  // GM edit — correct pipeline-generated fields
  // ---------------------------------------------------------------------------

  /// GM correction of a turn: null leaves a column alone, empty clears it.
  ///
  /// [playerStrategy] is prose and [strategyTags] its keywords, two columns: writing
  /// the keywords into `player_strategy` used to erase the pipeline's analysis.
  Future<void> updateTurn({
    required int turnId,
    String? title,
    String? summary,
    List<String>? thematicTags,
    String? playerStrategy,
    List<String>? strategyTags,
  }) {
    return (update(turnTurns)..where((t) => t.id.equals(turnId))).write(
      TurnTurnsCompanion(
        title: title != null ? Value(title.isEmpty ? null : title) : const Value.absent(),
        summary: summary != null ? Value(summary.isEmpty ? null : summary) : const Value.absent(),
        thematicTags: thematicTags != null
            ? Value(thematicTags.isEmpty ? null : jsonEncode(thematicTags))
            : const Value.absent(),
        playerStrategy: playerStrategy != null
            ? Value(playerStrategy.isEmpty ? null : playerStrategy)
            : const Value.absent(),
        strategyTags: strategyTags != null
            ? Value(strategyTags.isEmpty ? null : jsonEncode(strategyTags))
            : const Value.absent(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // GM-field lock — raw SQL (no codegen)
  // ---------------------------------------------------------------------------

  /// Reactive stream of GM-locked field names for a turn.
  Stream<Set<String>> watchGmFields(int turnId) {
    return customSelect(
      'SELECT gm_fields FROM turn_turns WHERE id = ?',
      variables: [Variable.withInt(turnId)],
      readsFrom: {turnTurns},
    ).watchSingleOrNull().map(
          (row) => _parseTurnGmFieldsJson(row?.read<String?>('gm_fields')),
        );
  }

  /// Persist the GM-locked fields list for a turn.
  Future<void> updateGmFields(int turnId, Set<String> fields) async {
    final encoded = fields.isEmpty ? null : jsonEncode(fields.toList()..sort());
    await customUpdate(
      'UPDATE turn_turns SET gm_fields = ? WHERE id = ?',
      variables: [
        encoded == null ? Variable<String>(null) : Variable.withString(encoded),
        Variable.withInt(turnId),
      ],
      updates: {turnTurns},
    );
  }

  /// Returns all unique thematic tags across all turns, sorted by frequency desc.
  Future<List<String>> allThematicTags() async {
    final rows = await (selectOnly(turnTurns)
          ..addColumns([turnTurns.thematicTags])
          ..where(turnTurns.thematicTags.isNotNull()))
        .get();

    final freq = <String, int>{};
    for (final row in rows) {
      final raw = row.read(turnTurns.thematicTags);
      if (raw == null) continue;
      for (final tag in (jsonDecode(raw) as List).cast<String>()) {
        freq[tag] = (freq[tag] ?? 0) + 1;
      }
    }
    // Sort by frequency descending, return tag names
    final sorted = freq.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.map((e) => e.key).toList();
  }
}

// ---------------------------------------------------------------------------
// GM-field lock helpers (raw SQL — no codegen needed)
// ---------------------------------------------------------------------------

/// Parse a JSON array of field names stored as TEXT in the DB.
Set<String> _parseTurnGmFieldsJson(String? raw) {
  if (raw == null || raw.isEmpty) return {};
  try {
    return Set<String>.from(jsonDecode(raw) as List);
  } catch (_) {
    return {};
  }
}

/// Data holder for turn detail page.
class TurnDetailData {
  final TurnRow turn;
  final String civName;
  final List<SegmentRow> segments;
  final int entityCount;

  const TurnDetailData({
    required this.turn,
    required this.civName,
    required this.segments,
    required this.entityCount,
  });
}
