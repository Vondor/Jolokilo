// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The database is damaged while the app is open. Android then deletes it as
/// soon as a statement on the connection in use meets the damage.
@TestOn('linux')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_opener.dart';
import 'package:jolokilo/data/database_problem.dart';

import '../support.dart';
import 'support.dart';

void main() {
  const pageSize = 4096;
  late Directory folder;
  late AndroidLikeFactory android;
  late DatabaseOpener opener;
  late File file;
  late MemoryPlace place;
  late JolokiloDatabase database;

  /// The closed file, whole.
  late Uint8List whole;
  late String before;

  setUp(() async {
    problems.clear();
    folder = Directory.systemTemp.createTempSync('jolokilo');
    android = AndroidLikeFactory();
    opener = openerFor(folder, factory: android);
    file = opener.files.database;
    place = MemoryPlace();
    database = await opener.open();
    await fill(database);
    await finishWorkout(database);
    before = await training(database);
    await database.close();
    whole = file.readAsBytesSync();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  void damage(int page) {
    final access = file.openSync(mode: FileMode.append)
      ..setPositionSync((page - 1) * pageSize)
      ..writeFromSync(List.filled(64, 0xAB));
    access.closeSync();
  }

  Future<void> startAnew() async {
    for (final it in folder.listSync()) {
      it.deleteSync(recursive: true);
    }
    file.writeAsBytesSync(whole);
    android.deleted.clear();
    place
      ..files.clear()
      ..before = null;
    database = await opener.open();
  }

  Future<void> close() async {
    try {
      await database.close();
    } on Exception {
      // Its file is gone.
    }
  }

  Matcher problem(DatabaseProblemKind kind) =>
      throwsA(isA<DatabaseProblem>().having((it) => it.kind, 'kind', kind));

  test(
    'before a backup or a restore: whatever page it is, the file stays',
    () async {
      final pages = whole.length ~/ pageSize;
      expect(pages, greaterThan(20));
      var found = 0;
      for (var page = 1; page <= pages; page++) {
        await startAnew();
        final backups = backupsOf(folder, database, factory: android);
        expect((await backups.backUp(place, placeName: 'x')).failure, isNull);
        final ready = await backups.prepare(place, place.files.keys.single);
        damage(page);
        final damaged = file.readAsBytesSync();

        final run = await backups.backUp(place, placeName: 'x');
        expect(android.deleted, isNot(contains(file.path)), reason: '$page');
        if (run.failure != null) {
          found++;
          expect(BackupFailure.of(run), BackupFailure.databaseDamaged);
          expect(file.readAsBytesSync(), damaged, reason: 'page $page');
          expect(place.files, hasLength(1));
        }
        await backups
            .restore(ready)
            .then<void>((_) {}, onError: (Object it) => it as RestoreProblem);
        expect(android.deleted, isNot(contains(file.path)), reason: '$page');
        expect(file.existsSync(), isTrue);
        await close();
        if (run.failure != null) {
          await expectLater(
            opener.open(),
            problem(DatabaseProblemKind.damaged),
          );
        }
      }
      expect(found, greaterThan(pages * 3 ~/ 4));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('during a backup: what is lost comes back at the next start', () async {
    var lost = 0;
    for (final step in ['list', 'write', 'read']) {
      for (var page = 1; page <= whole.length ~/ pageSize; page++) {
        await startAnew();
        var isDone = false;
        place.before = (at, _) {
          if (at == step && !isDone) damage(page);
          isDone = isDone || at == step;
        };
        final run = await backupsOf(
          folder,
          database,
          factory: android,
        ).backUp(place, placeName: 'x');
        await close();
        final reason = '$step, page $page';
        final copy = opener.files.beforeBackup;
        if (file.existsSync()) {
          // Damaged but there, or in a place that holds nothing.
          expect(copy.existsSync(), run.failure != null, reason: reason);
          continue;
        }
        lost++;
        expect(
          BackupFailure.of(run),
          BackupFailure.databaseDamaged,
          reason: reason,
        );
        await expectLater(
          opener.open(),
          problem(DatabaseProblemKind.missing),
          reason: reason,
        );
        await opener.takeNewestCopy();
        database = await opener.open();
        expect(await training(database), before, reason: reason);
        // The next backup is a normal one again.
        final next = await backupsOf(
          folder,
          database,
          factory: android,
        ).backUp(place, placeName: 'x');
        expect(next.failure, isNull, reason: '$problems');
        expect(copy.existsSync(), isFalse);
        await database.close();
      }
    }
    // Otherwise this test shows nothing.
    expect(lost, greaterThan(3));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
