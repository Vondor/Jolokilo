// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Only looking at a damaged database must not lose it: Android deletes it as
/// soon as a statement on a connection that can write meets the damage.
@TestOn('linux')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_opener.dart';
import 'package:jolokilo/data/database_problem.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/tables.dart';

import '../backup/support.dart' show backupsOf;
import '../support.dart';

void main() {
  const pageSize = 4096;
  late Directory folder;
  late AndroidLikeFactory android;
  late DatabaseOpener opener;
  late File file;
  late JolokiloDatabase database;

  /// The closed file, whole.
  late Uint8List whole;
  final exercises = ExerciseList.parse(
    File(ExerciseList.asset).readAsStringSync(),
  );

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    android = AndroidLikeFactory();
    opener = openerFor(folder, factory: android);
    file = opener.files.database;
    database = await opener.open();
    await fill(database);
    await database.close();
    whole = file.readAsBytesSync();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<void> startAnew() async {
    for (final it in folder.listSync()) {
      it.deleteSync(recursive: true);
    }
    file.writeAsBytesSync(whole);
    database = await opener.open();
  }

  void damage(int page) {
    final access = file.openSync(mode: FileMode.append)
      ..setPositionSync((page - 1) * pageSize)
      ..writeFromSync(List.filled(64, 0xAB));
    access.closeSync();
  }

  /// The database with what SQLite keeps beside it. Not `-shm`: only locks,
  /// readers write there too.
  Map<String, Uint8List> files() => {
    for (final suffix in ['', '-journal', '-wal'])
      if (File('${file.path}$suffix') case final it when it.existsSync())
        suffix: it.readAsBytesSync(),
  };

  Future<ExportCounts> export() => writeExport(
    database,
    file: File('${folder.path}/export.json'),
    exercises: exercises,
    language: 'en',
    now: DateTime(2026, 12, 29),
  );

  /// Null if it worked.
  Future<Object?> errorOf(Future<Object?> work) =>
      work.then<Object?>((_) => null, onError: (Object it) => it);

  for (final hasNotes in [false, true]) {
    test('whatever page is damaged${hasNotes ? ', with a -wal file' : ''}: no '
        'export, and every file is still there and unchanged', () async {
      final pages = whole.length ~/ pageSize;
      expect(pages, greaterThan(20));
      var found = 0;
      for (var page = 1; page <= pages; page++) {
        await startAnew();
        if (hasNotes) {
          await database.read.sql('PRAGMA journal_mode = WAL');
          await database.write(
            (it) => it.change(Folders.table, 'f1', [Folders.name('New')]),
          );
        }
        damage(page);
        final before = files();
        expect(before.containsKey('-wal'), hasNotes);

        final reason = 'page $page';
        final backups = backupsOf(folder, database, factory: android);
        await errorOf(database.readTogetherBeside(countForExport));
        await errorOf(backups.contentHere());
        final error = await errorOf(export());
        expect(android.deleted, isEmpty, reason: reason);
        expect(files(), before, reason: reason);
        if (error != null) {
          found++;
          expect(error, isA<Exception>(), reason: reason);
        }
        try {
          await database.close();
        } on Exception {
          // It is damaged.
        }
        android.deleted.clear();
      }
      // In the others was nothing, or what was new is in the -wal file.
      expect(found, greaterThan(pages * 3 ~/ 4));
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('nothing comes out of a file with a hidden damage', () async {
    // Pages of indexes that nothing names any more: no question of the export
    // comes there, only the look at all pages finds them.
    await startAnew();
    await database.write((it) async {
      await it.run('PRAGMA writable_schema = ON');
      await it.run(
        "DELETE FROM sqlite_master WHERE type = 'index' AND sql IS NOT NULL",
      );
    });
    expect(
      await errorOf(export()),
      isA<DatabaseProblem>().having(
        (it) => it.kind,
        'kind',
        DatabaseProblemKind.damaged,
      ),
    );
    await database.close();
  });
}
