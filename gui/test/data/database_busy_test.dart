// The app and its bot open the same base. When one opens it while the other writes, it
// must wait its turn: failing at once shows an empty app, or skips a schema change
// without a word.
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/data/database.dart';

void main() {
  test('opening a base that is being written waits, and still updates its schema', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true; // two connections on purpose
    final dir = Directory.systemTemp.createTempSync('aurelm_busy_');
    final file = File('${dir.path}/partie.db');
    addTearDown(() => dir.deleteSync(recursive: true));

    final writer = AurelmDatabase(NativeDatabase(file));
    addTearDown(writer.close);
    await writer.customStatement('CREATE TABLE something (id INTEGER)');
    await writer.customStatement('BEGIN EXCLUSIVE');

    final app = AurelmDatabase.open(file.path);
    addTearDown(app.close);
    final tables = app
        .customSelect("SELECT name FROM sqlite_master WHERE name = 'map_paintings'")
        .get();
    // Longer than the opening takes, far shorter than the wait it is allowed.
    final released = Future<void>.delayed(
        const Duration(seconds: 2), () => writer.customStatement('COMMIT'));

    expect(await tables, hasLength(1));
    await released;
  });
}
