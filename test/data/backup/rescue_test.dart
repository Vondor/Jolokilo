// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// A database that is still there but can't be opened, on a phone that would
/// delete it: the copy beside it or a backup takes its place, and it is kept.
@TestOn('linux')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database_opener.dart';
import 'package:jolokilo/data/database_problem.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support.dart';
import 'dying.dart';
import 'support.dart';

void main() {
  late Directory root;
  late Directory folder;
  late DatabaseOpener opener;
  late File file;
  late MemoryPlace place;
  late String before;
  late Uint8List damaged;

  Backups rescue([DatabaseFactory? factory]) => Backups(
    factory: factory ?? databaseFactoryFfi,
    folder: folder.path,
    database: null,
  );

  Future<String> openAndRead() async {
    final database = await openerFor(folder).open();
    try {
      return await training(database);
    } finally {
      await database.close();
    }
  }

  List<File> keptOnes() => [
    for (final it in Directory('${folder.path}/damaged').listSync()) it as File,
  ]..sort((a, b) => a.path.compareTo(b.path));

  /// From the second page on: the file still says that it is a database.
  void damage() {
    final access = file.openSync(mode: FileMode.append)
      ..setPositionSync(100)
      ..writeFromSync(List.filled(9000, 0xAB));
    access.closeSync();
    damaged = file.readAsBytesSync();
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('jolokilo');
    folder = Directory('${root.path}/app')..createSync();
    opener = openerFor(folder);
    file = opener.files.database;
    place = MemoryPlace();
    final database = await opener.open();
    await fill(database);
    await finishWorkout(database);
    before = await training(database);
    final run = await backupsOf(
      folder,
      database,
    ).backUp(place, placeName: 'folder');
    expect(run.failure, isNull);
    await database.close();
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<DatabaseProblem> problem() async {
    try {
      await (await opener.open()).close();
    } on DatabaseProblem catch (problem) {
      return problem;
    }
    fail('It opened');
  }

  test(
    'the problem says of when the good copy is; without one it does not',
    () async {
      damage();
      expect((await problem()).kind, DatabaseProblemKind.damaged);
      expect((await problem()).copyMade, isNull);
      // One that is damaged itself is none.
      opener.files.copies.createSync();
      file.copySync('${opener.files.copies.path}/000001-version-1.db');
      expect((await problem()).copyMade, isNull);
      expect(file.readAsBytesSync(), damaged);
    },
  );

  test('the copy takes its place, and the damaged one is kept', () async {
    await opener.files.makeCopy(1);
    damage();
    expect((await problem()).copyMade, isNotNull);
    // Not by accident.
    await opener.takeNewestCopy().then<void>((_) {}, onError: (_) {});
    expect(file.readAsBytesSync(), damaged);

    await opener.takeNewestCopy(insteadOfDamaged: true);
    expect(await openAndRead(), before);
    expect(keptOnes().single.readAsBytesSync(), damaged);
    expect(opener.files.finishedCopies(), hasLength(1));
  });

  test('a backup takes its place, and the damaged one is kept', () async {
    damage();
    final backups = rescue();
    expect(await backups.earlierStates(), isEmpty);
    final found = await backups.list(place);
    final ready = await backups.prepare(place, found.single.name);
    expect(ready.plans, found.single.plans);
    expect(ready.workouts, isPositive);
    expect(file.readAsBytesSync(), damaged);
    await backups.restore(ready);
    expect(await openAndRead(), before);
    expect(keptOnes().single.readAsBytesSync(), damaged);
  });

  test('a backup instead of a missing one', () async {
    await opener.files.makeCopy(1);
    file.deleteSync();
    expect((await problem()).kind, DatabaseProblemKind.missing);
    final backups = rescue();
    await backups.restore(
      await backups.prepare(place, place.files.keys.single),
    );
    expect(await openAndRead(), before);
  });

  /// Ten more workouts, each backed up, by whatever took the place.
  Future<void> trainOn() async {
    final database = await openerFor(folder).open();
    final backups = backupsOf(folder, database);
    for (var i = 0; i < 10; i++) {
      final run = await backups.backUp(place, placeName: 'folder');
      expect(run.failure, isNull);
    }
    await database.close();
  }

  for (final way in [
    'damaged',
    'missing',
    'version 0',
    'from before a '
        'backup',
    'restored',
    'restored without a database',
    'back again',
  ]) {
    test('an older state that takes over ($way) never pushes out the backups '
        'of what was lost', () async {
      final older = file.readAsBytesSync();
      // Ten better ones.
      final database = await opener.open();
      final backups = backupsOf(folder, database);
      for (var i = 0; i < 9; i++) {
        await backups.backUp(place, placeName: 'folder');
      }
      final better = {...place.files.keys};
      expect(better, hasLength(10));
      Future<void> restoreFirst() async => backups.restore(
        await backups.prepare(place, (await backups.list(place)).last.name),
      );
      if (way == 'restored') await restoreFirst();
      if (way == 'back again') {
        await restoreFirst();
        final next = await openerFor(folder).open();
        final later = backupsOf(folder, next);
        await later.restore(
          await later.prepareEarlier((await later.earlierStates()).single),
        );
        await next.close();
      }
      await database.close();
      final isCopy = ['damaged', 'missing', 'version 0'].contains(way);
      if (isCopy) {
        opener.files.copies.createSync();
        File('${opener.files.copies.path}/000001-version-1.db')
            .writeAsBytesSync(older);
      }
      switch (way) {
        case 'damaged':
          damage();
          await opener.takeNewestCopy(insteadOfDamaged: true);
        case 'missing':
          file.deleteSync();
          await opener.takeNewestCopy();
        case 'version 0':
          file.writeAsBytesSync([]);
          await opener.takeNewestCopy();
        case 'from before a backup':
          opener.files.beforeBackup.writeAsBytesSync(older);
          damage();
          await opener.takeNewestCopy(insteadOfDamaged: true);
        case 'restored without a database':
          damage();
          final backups = rescue();
          await backups.restore(await backups.prepare(place, better.first));
      }
      await trainOn();
      expect(place.files.keys, containsAll(better));
      expect(place.files, hasLength(20));
    });
  }

  test('whoever takes over does not know whether the backup was on, and says '
      'so', () async {
    Future<Object?> stored() async {
      final database = await openerFor(folder).open();
      try {
        return await database.read.setting('backup');
      } finally {
        await database.close();
      }
    }

    final database = await opener.open();
    await database.write(
      (writer) => writer.setSetting('backup', {'on': true, 'covers': 'x'}),
    );
    await database.close();
    await opener.files.makeCopy(1);
    damage();
    await opener.takeNewestCopy(insteadOfDamaged: true);
    expect(await stored(), {'on': false, 'ask': true});
    damage();
    final backups = rescue();
    await backups.restore(
      await backups.prepare(place, place.files.keys.single),
    );
    expect(await stored(), {'on': false, 'ask': true});
  });

  test(
    'what a cut-off try left beside the copy does not get into it',
    () async {
      final copy = await opener.files.makeCopy(1);
      File('${copy.parent.path}/unfinished-journal')
          .writeAsBytesSync(List.filled(9000, 0xAB));
      damage();
      await opener.takeNewestCopy(insteadOfDamaged: true);
      expect(await openAndRead(), before);
      expect(copy.parent.listSync(), hasLength(1));
    },
  );

  test('one that can be read after all is the way back', () async {
    final backups = rescue();
    await backups.restore(
      await backups.prepare(place, place.files.keys.single),
    );
    expect(Directory('${folder.path}/damaged').existsSync(), isFalse);
    expect(await rescue().earlierStates(), hasLength(1));
  });

  test('the last three damaged ones stay', () async {
    for (var i = 1; i <= 5; i++) {
      damage();
      file.writeAsBytesSync([i], mode: FileMode.append);
      final backups = rescue();
      await backups.restore(
        await backups.prepare(place, place.files.keys.single),
      );
      expect(await openAndRead(), before);
    }
    expect([for (final it in keptOnes()) it.readAsBytesSync().last], [3, 4, 5]);
  });

  for (final way in ['copy', 'backup']) {
    test('the app ends at any step of it ($way): the damaged one is there '
        'until the good one is, and never lost', () async {
      if (way == 'copy') await opener.files.makeCopy(1);
      damage();
      final start = Directory('${root.path}/start');
      void copy(Directory from, Directory to) {
        if (to.existsSync()) to.deleteSync(recursive: true);
        Process.runSync('cp', ['-r', from.path, to.path]);
      }

      copy(folder, start);
      var old = 0;
      var replaced = 0;
      final ends = <String>{};
      for (var step = 1; ; step++) {
        copy(start, folder);
        final app = Dying(step);
        await app
            .run(() async {
              if (way == 'copy') {
                return openerFor(
                  folder,
                  factory: app.factory,
                ).takeNewestCopy(insteadOfDamaged: true);
              }
              final backups = rescue(app.factory);
              await backups.restore(
                await backups.prepare(place, place.files.keys.single),
              );
            })
            .catchError((_) {});
        await app.closeAll();
        ends.add('${app.lastStep}'.split(' ').first);
        String? after;
        try {
          after = await openAndRead();
        } on DatabaseProblem catch (problem) {
          expect(problem.kind, DatabaseProblemKind.damaged);
        }
        if (after == null) {
          expect(replaced, 0, reason: 'once replaced, it stays so');
          expect(file.readAsBytesSync(), damaged, reason: app.lastStep);
          old++;
        } else {
          expect(after, before, reason: app.lastStep);
          expect(
            keptOnes().single.readAsBytesSync(),
            damaged,
            reason: app.lastStep,
          );
          replaced++;
        }
        if (!app.isDead) break;
      }
      expect(old, greaterThan(2), reason: '$ends');
      expect(replaced, greaterThan(2), reason: '$ends');
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('a file the app has not finished writing is no backup', () async {
    final name = place.files.keys.single;
    place.files['$name.part'] = place.files[name]!;
    place.files['$name.PART'] = Uint8List(3);
    place.files['$name.jolokilo (1).part'] = Uint8List(3);
    final backups = rescue();
    expect([for (final it in await backups.list(place)) it.name], [name]);
    expect(await backups.count(place), 1);
  });
}
