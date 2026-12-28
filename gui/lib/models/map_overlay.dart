import 'dart:typed_data';

import 'custom_icon.dart';
import 'place_kind.dart';

/// What the home map draws over its image. One small class per kind of marker:
/// unlike the editor's rows, they carry only what the map shows, so a large grid
/// costs nothing for its empty cells.

/// A chronicle event on a cell (`map_cell_events`).
class MapEvent {
  const MapEvent({
    required this.id,
    required this.q,
    required this.r,
    required this.type,
    required this.description,
    this.turnId,
    this.turnNumber,
    this.civName,
  });

  final int id;
  final int q;
  final int r;

  /// settlement|battle|discovery|diplomatic|note|migration|disaster
  final String type;
  final String description;

  /// The turn it happened in; both null when the event is undated.
  final int? turnId;
  final int? turnNumber;

  /// Civ whose turn it is — turn numbers alone are ambiguous across civs.
  final String? civName;
}

/// A named cell: a GM label, or the entity attached to the cell.
class MapPlace {
  const MapPlace({
    required this.q,
    required this.r,
    required this.name,
    this.entityId,
    this.pickedKind,
    this.icon,
  });

  final int q;
  final int r;
  final String name;

  /// Entity whose sheet the place opens; null for a bare label.
  final int? entityId;

  /// Kind chosen by the GM or the agent; null = read from the name.
  final PlaceKind? pickedKind;

  /// The GM's image for this very place; null = the icon of its kind.
  final CustomIcon? icon;

  PlaceKind get kind => pickedKind ?? PlaceKind.fromName(name);
}

/// An entity's pawn (`map_entity_pawns`).
class MapToken {
  const MapToken({
    required this.entityId,
    required this.q,
    required this.r,
    required this.name,
    this.image,
  });

  final int entityId;
  final int q;
  final int r;
  final String name;

  /// Custom icon from the asset library, if the GM set one.
  final Uint8List? image;
}

/// A cell controlled by a civilisation.
class TerritoryCell {
  const TerritoryCell({required this.q, required this.r, required this.civId});

  final int q;
  final int r;
  final int civId;
}
