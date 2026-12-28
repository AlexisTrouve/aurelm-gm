import 'dart:convert';

import '../data/database.dart';

class EntityWithDetails {
  final EntityRow entity;
  final List<String> aliases;
  final int mentionCount;

  const EntityWithDetails({
    required this.entity,
    required this.aliases,
    required this.mentionCount,
  });

  /// Semantic tags as a fresh, mutable list (the column stores a JSON array).
  /// Unreadable content counts as "no tags": the pipeline writes this column and
  /// a bad value must not take the whole sheet down.
  List<String> get tags {
    final raw = entity.tags;
    if (raw == null || raw.isEmpty) return [];
    try {
      return List<String>.from(jsonDecode(raw) as List);
    } catch (_) {
      return [];
    }
  }
}
