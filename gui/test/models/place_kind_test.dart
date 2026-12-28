import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/models/place_kind.dart';

void main() {
  test('the first telling word of the name gives the kind', () {
    const expected = {
      'Port d\'Essai': PlaceKind.port,
      'Fort des Cimes': PlaceKind.fort,
      'Ruines du Vieux Temple': PlaceKind.ruins,
      'La Forêt Sombre': PlaceKind.forest,
      'Gué Clair': PlaceKind.river,
      'MONTS GRIS': PlaceKind.mountain,
      'Châteaux Jumeaux': PlaceKind.fort,
    };
    expected.forEach((name, kind) => expect(PlaceKind.fromName(name), kind, reason: name));
  });

  test('a word hidden inside another does not count', () {
    expect(PlaceKind.fromName('Portance'), PlaceKind.landmark);
    expect(PlaceKind.fromName('Borne du Levant'), PlaceKind.landmark);
    expect(PlaceKind.fromName(''), PlaceKind.landmark);
  });

  test('every kind has an icon file', () {
    for (final k in PlaceKind.values) {
      expect(File('assets/map_icons/${k.iconName}.png').existsSync(), isTrue, reason: k.name);
    }
  });

  test('the bot knows the same kinds', () {
    final source = File('../bot/map_places.py').readAsStringSync();
    final body = RegExp(r'PLACE_KINDS = \(([^)]*)\)').firstMatch(source)!.group(1)!;
    final names = RegExp('"([a-z]+)"').allMatches(body).map((m) => m.group(1)).toSet();
    expect(names, PlaceKind.values.map((k) => k.name).toSet());
  });
}
