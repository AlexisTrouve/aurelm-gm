// Every marker has its painted icon: a missing one only shows at runtime.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/screens/home/world_map/event_kind.dart';

void main() {
  test('each event kind has an icon file', () {
    for (final name in EventKind.values.map((k) => k.name)) {
      expect(File('assets/map_icons/$name.png').existsSync(), isTrue, reason: name);
    }
  });

  test('an unknown type reads as a note', () {
    expect(EventKind.of('inconnu'), EventKind.note);
    expect(EventKind.of('discovery').label, 'Découverte');
  });
}
