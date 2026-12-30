// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backup_file.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_opener.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../made_up_version_2.dart';
import '../support.dart';
import 'support.dart';

void main() {
  late Directory folder;
  late JolokiloDatabase database;
  late MemoryPlace place;
  late Backups backups;
  var clock = berlin('2026-12-29T18:05:00');

  Future<void> open({Layout layout = jolokiloLayout}) async {
    database = await openerFor(folder, layout: layout).open();
    backups = backupsOf(folder, database, layout: layout, now: () => clock);
  }

  setUp(() async {
    problems.clear();
    clock = berlin('2026-12-29T18:05:00');
    folder = Directory.systemTemp.createTempSync('jolokilo');
    place = MemoryPlace();
    await open();
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<void> fillSample() async {
    await fill(database);
    await finishWorkout(database);
  }

  Future<String> backUp() async {
    final before = {...place.files.keys};
    final run = await backups.backUp(place, placeName: 'folder');
    expect(run.failure, isNull, reason: '$problems');
    return place.files.keys.singleWhere((it) => !before.contains(it));
  }

  Future<void> restore(String name, {Layout layout = jolokiloLayout}) async {
    await backups.restore(await backups.prepare(place, name));
    await open(layout: layout);
  }

  Matcher problem(RestoreProblemKind kind) =>
      throwsA(isA<RestoreProblem>().having((it) => it.kind, 'kind', kind));

  /// Nothing of the work is left lying about.
  void expectTidy() {
    final work = Directory('${folder.path}/backup');
    expect(work.existsSync() ? work.listSync() : const <Object>[], isEmpty);
    expect([
      for (final it in folder.listSync())
        if (it.path.contains('looking') || it.path.contains('putting')) it,
    ], isEmpty);
  }

  group('making', () {
    test('the file says what it is, and the sample comes back', () async {
      await fillSample();
      final before = await training(database);
      final name = await backUp();
      expect(
        name,
        matches(
          RegExp(r'^jolokilo-2026-12-29-19\.05-[0-9a-f]{8}-1\.jolokilo$'),
        ),
      );
      final lines = String.fromCharCodes(place.files[name]!, 0, 600);
      expect(lines, startsWith('JOLOKILO-BACKUP 1\n{"app":"jolokilo",'));
      expect(lines, contains('"protection":"none"'));
      expect(lines, contains('}\nSQLite format 3\x00'));
      expectTidy();

      final found = (await backups.list(place)).single;
      final counts = await countForExport(database);
      expect(found.state, BackupState.good);
      expect(found.made, clock);
      expect((found.plans, found.workouts), (counts.plans, counts.workouts));

      await database.write(
        (it) => it.change(Folders.table, 'f1', [Folders.name('Later')]),
      );
      final ready = await backups.prepare(place, name);
      expect((ready.plans, ready.workouts), (counts.plans, counts.workouts));
      expect(ready.made, clock);
      await backups.restore(ready);
      await open();
      expect(await training(database), before);
      expectTidy();
    });

    test('random databases come back row for row', () async {
      for (var seed = 0; seed < 25; seed++) {
        final random = Random(seed);
        await database.close();
        folder.deleteSync(recursive: true);
        folder.createSync();
        await open();
        await fillRandomly(database, random);
        final before = await training(database);
        final name = await backUp();
        await fillRandomly(database, random);
        await restore(name);
        expect(await training(database), before, reason: 'seed $seed');
      }
    });

    test(
      'while the app writes: always a whole state, and little waiting',
      () async {
        await fillSample();
        await database.write((it) => it.setSetting('much', 'x' * 20000000));
        var stop = false;
        var longest = Duration.zero;
        var round = 0;
        // Five folders at once: a backup has all five or none.
        final writing = () async {
          while (!stop) {
            final watch = Stopwatch()..start();
            final name = 'round ${round++}';
            await database.write((writer) async {
              for (var i = 0; i < 5; i++) {
                await writer.add(
                  Folders.table,
                  Folder(id: '$name-$i', name: name, position: i),
                );
              }
            });
            if (watch.elapsed > longest) longest = watch.elapsed;
            await Future<void>.delayed(const Duration(milliseconds: 1));
          }
        }();
        final names = [for (var i = 0; i < 4; i++) await backUp()];
        stop = true;
        await writing;
        expect(round, greaterThan(20));
        expect(longest, lessThan(const Duration(seconds: 1)));

        for (final name in names) {
          await restore(name);
          final rows = await database.read.sql(
            "SELECT count(*) AS n FROM folder WHERE name LIKE 'round %' "
            'GROUP BY name',
          );
          expect(rows, isNotEmpty);
          expect({for (final it in rows) it.columns['n']}, {5});
        }
      },
    );

    test(
      'a second connection that writes, and one with its own notes file',
      () async {
        await fillSample();
        await database.read.sql('PRAGMA journal_mode = WAL');
        final beside = await openerFor(folder).openBeside();
        await beside.write(
          (it) => it.change(Folders.table, 'f1', [Folders.name('Beside')]),
        );
        // It is not in the main file yet.
        expect(
          File('${folder.path}/jolokilo.db-wal').lengthSync(),
          greaterThan(0),
        );
        final before = await training(database);
        final name = await backUp();
        await beside.close();
        await database.write((it) => it.erase(Folders.table, 'f1'));
        await restore(name);
        expect(await training(database), before);
      },
    );

    test('a damaged database is no backup and pushes nothing out', () async {
      await fillSample();
      await database.write((it) => it.setSetting('much', 'x' * 100000));
      final good = await backUp();
      await database.close();
      final file = openerFor(folder).files.database;
      final whole = file.readAsBytesSync();
      await open();
      final broken = Uint8List.fromList(whole)
        ..fillRange(4096 * 5, whole.length, 0xAB);
      file.writeAsBytesSync(broken);
      final run = await backups.backUp(place, placeName: 'folder');
      expect(BackupFailure.of(run), isNotNull);
      expect(place.files.keys, [good]);
      expect(file.readAsBytesSync().sublist(4096 * 5), everyElement(0xAB));
      file.writeAsBytesSync(whole);
    });

    test('nothing at all in the app is a backup, too', () async {
      final name = await backUp();
      final before = await training(database);
      await fillSample();
      await restore(name);
      expect(await training(database), before);
    });
  });

  group('the place fails', () {
    const names = {
      PlaceProblem.full: BackupFailure.placeFull,
      PlaceProblem.gone: BackupFailure.placeGone,
      PlaceProblem.failed: BackupFailure.placeFailed,
      PlaceProblem.noSuchFile: BackupFailure.notAsWritten,
    };

    for (final MapEntry(key: problem, value: failure) in names.entries) {
      test('${problem.name}: at each step', () async {
        await fillSample();
        for (var i = 0; i < Backups.kept; i++) {
          await backUp();
        }
        final older = Map.of(place.files);
        final before = await training(database);
        for (final step in ['list', 'write', 'read']) {
          // Before anything happened, and after it did.
          for (final isBefore in [true, false]) {
            place.files
              ..clear()
              ..addAll(older);
            void fail(String at, String? name) {
              if (at == step) throw PlaceException(problem);
            }

            place.before = isBefore ? fail : null;
            place.after = isBefore ? null : fail;
            final run = await backups.backUp(place, placeName: 'folder');
            place.before = place.after = null;
            expect(BackupFailure.of(run), failure, reason: step);
            for (final MapEntry(:key, :value) in older.entries) {
              expect(place.files[key], same(value), reason: step);
            }
            expect(await training(database), before);
            final stored = await backups.lastRun();
            expect((stored!.id, stored.failure), (run.id, failure.stored));
            expectTidy();
          }
        }
        // Deleting older ones fails: the new one is still good.
        place.before = (at, name) {
          if (at == 'delete') throw PlaceException(problem);
        };
        await backUp();
        place.before = null;
        expect(place.files.length, greaterThan(Backups.kept));
        // The next one makes up for it.
        await backUp();
        expect(place.files, hasLength(Backups.kept));
      });
    }

    test('what comes back is not what was written', () async {
      await fillSample();
      for (var i = 0; i < Backups.kept; i++) {
        await backUp();
      }
      final older = {...place.files};
      final spoilers = <Uint8List Function(Uint8List)>[
        (it) => it.sublist(0, it.length ~/ 2),
        (it) => it.sublist(0, it.length - 1),
        (it) => Uint8List(0),
        (it) => Uint8List.fromList(it)..[it.length ~/ 2] ^= 1,
        // Good, but another one.
        (it) => older.values.first,
      ];
      for (final spoiler in spoilers) {
        place.spoil = spoiler;
        final run = await backups.backUp(place, placeName: 'folder');
        expect(BackupFailure.of(run), BackupFailure.notAsWritten);
        expect(place.files, older);
      }
      place.spoil = null;
      await backUp();
      expect(place.files, hasLength(Backups.kept));
    });
  });

  test('a place that never answers does not stop everything else', () async {
    await fillSample();
    await backUp();
    final quick = backupsOf(
      folder,
      database,
      answerWithin: const Duration(milliseconds: 100),
    );
    final name = place.files.keys.single;
    for (final step in ['list', 'write', 'read']) {
      place.silent = step;
      final run = await quick.backUp(place, placeName: 'folder');
      expect(BackupFailure.of(run), BackupFailure.placeFailed, reason: step);
      if (step == 'write') continue;
      await expectLater(
        quick.list(place),
        throwsA(
          isA<PlaceException>().having(
            (it) => it.problem,
            'problem',
            PlaceProblem.failed,
          ),
        ),
      );
      await expectLater(
        quick.prepare(place, name),
        problem(RestoreProblemKind.placeFailed),
      );
    }
    place.silent = null;
    expect((await quick.backUp(place, placeName: 'x')).failure, isNull);
    expectTidy();
  });

  group('which ones go', () {
    test('those that can never be read back do not pile up', () async {
      await fillSample();
      final good = [for (var i = 0; i < 4; i++) await backUp()];
      Future<String> unchecked() async {
        final before = {...place.files.keys};
        place.before = (step, _) {
          if (step == 'read') throw const PlaceException(PlaceProblem.failed);
        };
        final run = await backups.backUp(place, placeName: 'folder');
        place.before = null;
        expect(BackupFailure.of(run), BackupFailure.placeFailed);
        return place.files.keys.singleWhere((it) => !before.contains(it));
      }

      final names = [for (var i = 0; i < 12; i++) await unchecked()];
      expect(place.files.keys, [
        ...good,
        ...names.skip(12 - Backups.keptUnchecked),
      ]);
      // Seven good ones, and the next four look at all of them.
      for (var i = 0; i < 4; i++) {
        good.add(await backUp());
      }
      // Known to be good by now, they go only as the oldest of ten.
      final all = {...place.files.keys};
      final later = [for (var i = 0; i < 4; i++) await unchecked()];
      expect(place.files.keys.toSet(), {...all, ...later.skip(1)});
    });

    test('one of a series that only begins the same', () async {
      await fillSample();
      final first = await backUp();
      final series = first.split('-')[5];
      final header = BackupHeader(
        layout: 1,
        made: clock,
        series: series.padRight(32, '0'),
        number: 1,
        plans: 1,
        workouts: 1,
        databaseBytes: 10,
      );
      final from = File('${folder.path}/from')..writeAsBytesSync(Uint8List(10));
      final to = File('${folder.path}/to');
      await writeBackupFile(to, header, from);
      final foreign = 'jolokilo-2020-01-01-10.00-$series-1.jolokilo';
      place.files[foreign] = to.readAsBytesSync();
      expect(
        (await backups.list(place)).map((it) => it.state),
        everyElement(BackupState.good),
      );
      for (var i = 0; i < 12; i++) {
        await backUp();
      }
      expect(place.files, hasLength(Backups.kept + 1));
      expect(place.files.keys, contains(foreign));
    });

    test('the last ten stay, whatever the clock says', () async {
      await fillSample();
      final names = <String>[];
      final years = [2026, 2031, 2020, 2026, 1999, 2026, 2024];
      for (var i = 0; i < 25; i++) {
        clock = berlin('${years[i % years.length]}-06-01T10:00:00');
        names.add(await backUp());
        expect(
          place.files.keys.toSet(),
          names.skip(max(0, names.length - Backups.kept)).toSet(),
        );
      }
    });

    test('damaged ones do not count, and stay', () async {
      await fillSample();
      final names = [for (var i = 0; i < 9; i++) await backUp()];
      for (final name in names.skip(5)) {
        place.files[name] = place.files[name]!.sublist(100);
      }
      for (var i = 0; i < 5; i++) {
        await backUp();
      }
      // Ten good ones and four damaged ones.
      expect(place.files, hasLength(14));
      await backUp();
      expect(place.files.keys, isNot(contains(names[0])));
      expect(place.files.keys, containsAll(names.skip(1)));
    });

    test('files that are not ours stay, whatever they are called', () async {
      await fillSample();
      final first = await backUp();
      final series = first.split('-')[5];
      String named(int number) =>
          'jolokilo-2020-01-01-10.00-$series-$number.jolokilo';
      // One of another series under a name of this one.
      final other = Directory.systemTemp.createTempSync('jolokilo');
      final otherDatabase = await openerFor(other).open();
      final otherPlace = MemoryPlace();
      await backupsOf(other, otherDatabase).backUp(otherPlace, placeName: 'x');
      await otherDatabase.close();
      other.deleteSync(recursive: true);
      final foreign = {
        named(1): Uint8List.fromList([1, 2, 3]),
        named(2): otherPlace.files.values.single,
        // A copy of a good one under another number.
        named(3): place.files[first]!,
        otherPlace.files.keys.single: otherPlace.files.values.single,
        'holiday.jpg': Uint8List(10),
        'copy of $first': place.files[first]!,
        first.replaceFirst('.jolokilo', ' (1).jolokilo'): place.files[first]!,
        '../$first': place.files[first]!,
      };
      place.files.addAll(foreign);
      for (var i = 0; i < 15; i++) {
        await backUp();
      }
      for (final MapEntry(:key, :value) in foreign.entries) {
        expect(place.files[key], same(value), reason: key);
      }
      expect(place.files, hasLength(foreign.length + Backups.kept));
      expect(place.files.keys, isNot(contains(first)));
      // What can't be one of ours is never even read.
      expect(place.log.where((it) => it == 'read').length, lessThan(300));
    });

    test('an empty app never pushes out what was lost', () async {
      await fillSample();
      final names = [for (var i = 0; i < 10; i++) await backUp()];
      // The database is gone, and the app starts as if it were new.
      await database.close();
      folder.deleteSync(recursive: true);
      folder.createSync();
      await open();
      for (var i = 0; i < 12; i++) {
        await backUp();
      }
      expect(place.files.keys, containsAll(names));
      expect(place.files, hasLength(20));
    });

    test('after a restore the newer ones are safe, too', () async {
      await fillSample();
      final names = [for (var i = 0; i < 10; i++) await backUp()];
      await restore(names.first);
      for (var i = 0; i < 12; i++) {
        await backUp();
      }
      expect(place.files.keys, containsAll(names));
    });

    test('an older copy of the database does not count down', () async {
      await fillSample();
      for (var i = 0; i < 4; i++) {
        await backUp();
      }
      final setting = await database.read.setting(Backups.seriesSetting);
      final names = [for (var i = 0; i < 8; i++) await backUp()];
      await database.write(
        (it) => it.setSetting(Backups.seriesSetting, setting),
      );
      final next = await backUp();
      expect(next, endsWith('-13.jolokilo'));
      expect(place.files.keys, containsAll(names));
    });

    test('a series that can not be read starts anew', () async {
      for (final wrong in <Object>[
        'x',
        {'series': 7, 'last_number': 1},
        {'series': 'a' * 32, 'last_number': -5},
        {'series': 'a' * 31, 'last_number': 1},
      ]) {
        await database.write(
          (it) => it.setSetting(Backups.seriesSetting, wrong),
        );
        await backUp();
      }
      expect(place.files, hasLength(4));
    });
  });

  group('the list', () {
    test('has the damaged ones, newest first, and does not fail', () async {
      await fillSample();
      final names = <String>[];
      for (var i = 1; i <= 4; i++) {
        clock = berlin('2026-12-0${i}T10:00:00');
        names.add(await backUp());
      }
      final bytes = place.files[names[2]]!;
      place.files[names[2]] = Uint8List.fromList(bytes)
        ..[bytes.length - 500] ^= 4;
      place.files['x.jolokilo'] = Uint8List(0);
      place.files['holiday.jpg'] = Uint8List(10);
      final found = await backups.list(place);
      expect(
        [for (final it in found) it.name],
        [names[3], names[2], names[1], names[0], 'x.jolokilo'],
      );
      expect(
        [for (final it in found) it.state],
        [
          BackupState.good,
          BackupState.damaged,
          BackupState.good,
          BackupState.good,
          BackupState.damaged,
        ],
      );
      expect(found[1].made, berlin('2026-12-03T10:00:00'));
      expect(found[4].made, isNull);
      expectTidy();
    });

    test(
      'one file that can not be read now, and a place that is gone',
      () async {
        final name = await backUp();
        place.before = (step, _) {
          if (step == 'read') throw const PlaceException(PlaceProblem.failed);
        };
        final found = (await backups.list(place)).single;
        expect((found.name, found.state), (name, null));
        place.before = (step, _) {
          if (step == 'read') throw const PlaceException(PlaceProblem.gone);
        };
        await expectLater(backups.list(place), throwsA(isA<PlaceException>()));
        place.before = null;
        expect(await backups.list(place), hasLength(1));
      },
    );

    test('the last run and the last good one', () async {
      expect(await backups.lastRun(), isNull);
      final good = await backups.backUp(place, placeName: 'folder');
      place.before = (_, _) => throw const PlaceException(PlaceProblem.gone);
      clock = berlin('2020-01-01T10:00:00');
      final bad = await backups.backUp(place, placeName: 'folder');
      expect((await backups.lastRun())!.id, bad.id);
      expect((await backups.lastGoodRun())!.id, good.id);
      expect((await backups.lastGoodRun(place: 'folder'))!.id, good.id);
      expect(await backups.lastRun(place: 'elsewhere'), isNull);
    });
  });

  group('restoring', () {
    test('every one of ten in turn, and back to the start', () async {
      await fillSample();
      final states = <String, String>{};
      for (var i = 0; i < 10; i++) {
        await database.write((it) => it.setSetting('state', i));
        final state = await training(database);
        states[await backUp()] = state;
      }
      await database.write((it) => it.setSetting('state', 'at the start'));
      final before = await training(database);
      for (final MapEntry(:key, :value) in states.entries) {
        await restore(key);
        expect(await training(database), value);
      }
      final earlier = await backups.earlierStates();
      expect(earlier, hasLength(10));
      expect(earlier.last.plans, isNotNull);
      final ready = await backups.prepareEarlier(earlier.last);
      expect(
        (ready.plans, ready.workouts),
        (earlier.last.plans, earlier.last.workouts),
      );
      await backups.restore(ready);
      await open();
      expect(await training(database), before);
    });

    test('what belongs to this phone stays', () async {
      await fillSample();
      await database.write((writer) async {
        await writer.setSetting('asked_for_rest_signal', true);
        await writer.setSetting('language', 'pl');
      });
      final name = await backUp();
      // A new phone.
      await database.close();
      folder.deleteSync(recursive: true);
      folder.createSync();
      await open();
      await database.write((it) => it.setSetting('asked_for_exact_rest', true));
      await restore(name);
      expect(await database.read.setting('language'), 'pl');
      expect(await database.read.setting('asked_for_rest_signal'), isNull);
      expect(await database.read.setting('asked_for_exact_rest'), true);
      expect(await database.read.setting(Backups.seriesSetting), isNull);
      // No backup was made from here yet.
      expect(await backups.lastRun(), isNull);
      final run = await backups.backUp(place, placeName: 'folder');
      await restore(name);
      expect((await backups.lastRun())!.id, run.id);
    });

    test('a backup never decides what an AI may see', () async {
      await fillSample();
      Future<void> ai(String? value) =>
          database.write((it) => it.setSetting('ai', value));
      await ai('on,plans,workouts,body');
      final allOn = await backUp();
      // A phone that never turned it on, one that turned it off, and one that
      // allows less.
      for (final here in [null, 'off', 'on,plans']) {
        await ai(here);
        await restore(allOn);
        expect(await database.read.setting('ai'), here);
      }
    });

    test('not while a workout runs', () async {
      await fillSample();
      final name = await backUp();
      final ready = await backups.prepare(place, name);
      await database.write(
        (it) => it.add(
          Workouts.table,
          Workout(
            id: 'now',
            planId: null,
            folderId: null,
            planName: null,
            folderName: null,
            started: clock,
          ),
        ),
      );
      final before = await training(database);
      await expectLater(
        backups.prepare(place, name),
        problem(RestoreProblemKind.workoutRunning),
      );
      await expectLater(
        backups.restore(ready),
        problem(RestoreProblemKind.workoutRunning),
      );
      await open();
      expect(await training(database), before);
    });

    test(
      'an older layout runs the migrations, a newer one is refused',
      () async {
        await fillSample();
        final before = await contents(database);
        final old = await backUp();
        await database.close();
        await open(layout: version2);
        await database.write((it) => it.erase(Folders.table, 'f2'));
        await restore(old, layout: version2);
        expect(
          (await contents(database)).split('backup_run').first,
          before.split('backup_run').first,
        );
        expect(
          (await database.read.sql('SELECT DISTINCT colour FROM folder'))
              .single
              .columns['colour'],
          'green',
        );
        final newer = await backUp();
        // An app that knows only version 1.
        await database.close();
        folder.deleteSync(recursive: true);
        folder.createSync();
        await open();
        final untouched = await training(database);
        expect(
          {for (final it in await backups.list(place)) it.name: it.state},
          {old: BackupState.good, newer: BackupState.newer},
        );
        await expectLater(
          backups.prepare(place, newer),
          problem(RestoreProblemKind.newer),
        );
        expect(await training(database), untouched);
        expectTidy();
      },
    );

    test('a migration that fails changes nothing', () async {
      await fillSample();
      final name = await backUp();
      await database.close();
      Future<void> fails(Transaction transaction) =>
          transaction.execute('no SQL');
      final broken = Layout([...jolokiloLayout.migrations, fails]);
      await open();
      final before = await training(database);
      final updating = backupsOf(folder, database, layout: broken);
      await expectLater(
        updating.prepare(place, name),
        throwsA(isA<RestoreProblem>()),
      );
      expect(await training(database), before);
    });

    test(
      'the copy of what is there can not be made: nothing happens',
      () async {
        await fillSample();
        final name = await backUp();
        await database.write((it) => it.setSetting('later', 1));
        final before = await training(database);
        final ready = await backups.prepare(place, name);
        // A file where the folder should be.
        File('${folder.path}/copies-before-restore').writeAsStringSync('x');
        await expectLater(
          backups.restore(ready),
          throwsA(isA<RestoreProblem>()),
        );
        await open();
        expect(await training(database), before);
        File('${folder.path}/copies-before-restore').deleteSync();
        await restore(name);
        expect(await database.read.setting('later'), isNull);
      },
    );

    test(
      'a place that fails, a file that is not there, and saying no',
      () async {
        final name = await backUp();
        const kinds = {
          PlaceProblem.gone: RestoreProblemKind.placeGone,
          PlaceProblem.failed: RestoreProblemKind.placeFailed,
          PlaceProblem.full: RestoreProblemKind.phoneFull,
          PlaceProblem.noSuchFile: RestoreProblemKind.noSuchBackup,
        };
        for (final MapEntry(:key, :value) in kinds.entries) {
          for (final step in ['list', 'read']) {
            place.before = (at, _) {
              if (at == step) throw PlaceException(key);
            };
            await expectLater(backups.prepare(place, name), problem(value));
          }
        }
        place.before = null;
        await expectLater(
          backups.prepare(place, 'other.jolokilo'),
          problem(RestoreProblemKind.noSuchBackup),
        );
        await backups.discard(await backups.prepare(place, name));
        expectTidy();
      },
    );

    test('only the backup prepared last can be restored', () async {
      await fillSample();
      final name = await backUp();
      final first = await backups.prepare(place, name);
      await backups.prepare(place, name);
      await expectLater(
        backups.restore(first),
        problem(RestoreProblemKind.failed),
      );
    });

    test('everything at once waits its turn', () async {
      await fillSample();
      final name = await backUp();
      final results = await Future.wait([
        backups.backUp(place, placeName: 'a'),
        backups.list(place),
        backupsOf(folder, database).backUp(place, placeName: 'b'),
        backups.prepare(place, name),
        backups.backUp(place, placeName: 'c'),
      ]);
      expect((results[1] as List).length, 2);
      expect(place.files, hasLength(4));
      await backups.restore(results[3] as ReadyRestore);
    });
  });

  test('leftovers of a killed app do no harm', () async {
    // What a killed app can leave behind does not disturb a start.
    await fillSample();
    final before = await training(database);
    await database.close();
    Directory('${folder.path}/backup/restoring/x').createSync(recursive: true);
    File('${folder.path}/backup/restoring/x/jolokilo.db')
        .writeAsStringSync('half');
    File('${folder.path}/jolokilo.db.looking-backup').writeAsStringSync('half');
    final opener = DatabaseOpener(databaseFactoryFfi, folder.path);
    database = await opener.open();
    backups = backupsOf(folder, database);
    expect(await training(database), before);
    await backUp();
    await restore(place.files.keys.single);
    expectTidy();
  });
}
