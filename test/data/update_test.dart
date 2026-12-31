// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_problem.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/layout_v1.dart';
import 'package:jolokilo/data/layout_v2.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'made_up_version_3.dart';
import 'support.dart';

void main() {
  late Directory folder;
  late File file;
  late Directory copies;
  late String before;

  /// A filled database of version 2, closed.
  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    final database = await openerFor(folder).open();
    await fill(database);
    before = await contents(database);
    await database.close();
    file = openerFor(folder).files.database;
    copies = openerFor(folder).files.copies;
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<void> expectProblem(
    DatabaseProblemKind kind, {
    Layout layout = version3,
    DatabaseFactory? factory,
  }) => expectLater(
    openerFor(folder, layout: layout, factory: factory).open(),
    throwsA(isA<DatabaseProblem>().having((it) => it.kind, 'kind', kind)),
  );

  /// Everything is there and works, with the app of version 2.
  Future<void> expectAsBefore() async {
    final database = await openerFor(folder).open();
    expect(await contents(database), before);
    await database.write((it) => it.setSetting('test', true));
    await database.write((it) => it.setSetting('test', null));
    await database.close();
  }

  List<String> filesIn(Directory directory) =>
      [for (final it in directory.listSync()) it.uri.pathSegments.last]
        ..remove('');

  Layout failing(Future<void> Function(Transaction transaction) failure) =>
      Layout([
        createVersion1,
        updateToVersion2,
        (transaction) async {
          await makeUpVersion3(transaction);
          await failure(transaction);
        },
      ]);

  test('an update keeps everything and leaves a copy of before', () async {
    final bytes = file.readAsBytesSync();
    final database = await openerFor(folder, layout: version3).open();
    expect(await contents(database), before);
    final plans = await database.read.sql(
      'SELECT exercises, colour, folder.name FROM plan '
      'JOIN folder ON folder_id = folder.id ORDER BY plan.id',
    );
    expect(
      [for (final row in plans) row.columns.values.toList()],
      [
        [2, 'green', 'Push Pull Legs'],
        [0, 'green', 'Holiday'],
      ],
    );
    // Links to the rebuilt table still work.
    await expectLater(
      database.write(
        (it) => it.change(Plans.table, 'p1', [Plans.folderId('nowhere')]),
      ),
      throwsA(isA<DatabaseException>()),
    );
    await database.close();

    expect(filesIn(copies), ['000001-version-2.db']);
    expect(File('${copies.path}/000001-version-2.db').readAsBytesSync(), bytes);
    expect(filesIn(folder), ['jolokilo.db']);

    // The next start changes nothing.
    await (await openerFor(folder, layout: version3).open()).close();
    expect(filesIn(copies), hasLength(1));
  });

  test('a new file is the same as an updated one', () async {
    final fresh = Directory.systemTemp.createTempSync('jolokilo');
    addTearDown(() => fresh.deleteSync(recursive: true));
    Future<List<Object?>> layoutOf(Directory folder) async {
      final database = await openerFor(folder, layout: version3).open();
      final rows = await database.read.sql(
        'SELECT name, sql FROM sqlite_master ORDER BY name',
      );
      await database.close();
      return [for (final row in rows) '${row.columns}'];
    }

    expect(await layoutOf(fresh), await layoutOf(folder));
    expect(Directory('${fresh.path}/copies-before-update').existsSync(), false);
  });

  group('a failed migration puts the old file back:', () {
    final failures = <String, Future<void> Function(Transaction transaction)>{
      'an error in the code': (_) async => throw StateError('mistake'),
      'wrong SQL': (it) => it.execute('SELECT nothing FROM nowhere'),
      'links to nothing': (it) =>
          it.execute("DELETE FROM folder WHERE id='f1'"),
    };
    for (final MapEntry(key: name, value: failure) in failures.entries) {
      test(name, () async {
        final bytes = file.readAsBytesSync();
        await expectProblem(
          DatabaseProblemKind.updateFailed,
          layout: failing(failure),
        );
        expect(file.readAsBytesSync(), bytes);
        expect(filesIn(copies), isEmpty);
        expect(filesIn(folder), ['jolokilo.db']);
        await expectAsBefore();
        // And the repaired update works.
        final database = await openerFor(folder, layout: version3).open();
        expect(await contents(database), before);
        await database.close();
      });
    }

    test('the phone gets full in the middle', () async {
      // SQLite itself gives up here, as it does on a full phone.
      await expectProblem(
        DatabaseProblemKind.phoneFull,
        layout: failing((transaction) async {
          final pages =
              (await transaction.rawQuery('PRAGMA page_count'))
                      .single
                      .values
                      .single!
                  as int;
          await transaction.rawQuery('PRAGMA max_page_count = ${pages + 5}');
          await transaction.execute('CREATE TABLE much (text TEXT)');
          for (var i = 0; i < 100; i++) {
            await transaction.insert('much', {'text': 'x' * 4000});
          }
        }),
      );
      await expectAsBefore();
    });

    test('a migration that damages the file after all', () async {
      // The transaction is stored, the check after it fails.
      await expectProblem(
        DatabaseProblemKind.updateFailed,
        layout: failing((transaction) async {
          await transaction.execute('PRAGMA writable_schema = ON');
          await transaction.execute(
            "UPDATE sqlite_master SET rootpage = 2 WHERE name = 'plan'",
          );
        }),
      );
      await expectAsBefore();
    });
  });

  group('without a copy there is no update:', () {
    late List<int> bytes;
    setUp(() => bytes = file.readAsBytesSync());

    test('the phone is full', () async {
      copies.createSync();
      // Linux answers every write to this file with "no space left".
      Link('${copies.path}/unfinished').createSync('/dev/full');
      await expectProblem(DatabaseProblemKind.phoneFull);
      expect(file.readAsBytesSync(), bytes);
      expect(openerFor(folder).files.finishedCopies(), isEmpty);
      await expectAsBefore();
    }, testOn: 'linux');

    test('the folder can not be made', () async {
      File(copies.path).writeAsStringSync('in the way');
      await expectProblem(DatabaseProblemKind.copyFailed);
      expect(file.readAsBytesSync(), bytes);
      await expectAsBefore();
    });
  });

  test('the last three copies are kept, whatever the clock says', () async {
    final migrations = [...version3.migrations];
    for (var version = 4; version <= 7; version++) {
      migrations.add(
        (it) => it.execute('CREATE TABLE made_up_$version (id TEXT)'),
      );
      final layout = Layout([...migrations]);
      await (await openerFor(folder, layout: layout).open()).close();
    }
    expect(filesIn(copies)..sort(), [
      '000002-version-4.db',
      '000003-version-5.db',
      '000004-version-6.db',
    ]);
    final copy = await databaseFactoryFfi.openDatabase(
      '${copies.path}/000002-version-4.db',
    );
    expect(await copy.query('logged_set'), hasLength(3));
    await copy.close();
  });

  test('a newer file is refused and not touched', () async {
    await (await openerFor(folder, layout: version3).open()).close();
    final bytes = file.readAsBytesSync();
    final time = file.lastModifiedSync();
    await expectProblem(DatabaseProblemKind.newer, layout: jolokiloLayout);
    expect(file.readAsBytesSync(), bytes);
    expect(file.lastModifiedSync(), time);
    expect(filesIn(folder), ['jolokilo.db']);
  });

  group('a damaged file is refused and not touched:', () {
    Future<void> check() async {
      final bytes = file.readAsBytesSync();
      for (final factory in [databaseFactoryFfi, AndroidLikeFactory()]) {
        for (final layout in [jolokiloLayout, version3]) {
          await expectProblem(
            DatabaseProblemKind.damaged,
            layout: layout,
            factory: factory,
          );
        }
      }
      expect(file.readAsBytesSync(), bytes);
      expect(filesIn(folder), ['jolokilo.db']);
    }

    test('no database at all', () async {
      file.writeAsStringSync('This is a text. ' * 500);
      await check();
    });
    test('holes in it', () async {
      final bytes = file.readAsBytesSync();
      final random = Random(1);
      for (var i = 4096; i < bytes.length; i++) {
        bytes[i] = random.nextInt(256);
      }
      file.writeAsBytesSync(bytes);
      await check();
    });
    test('cut off', () async {
      final bytes = file.readAsBytesSync();
      file.writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));
      await check();
    });
    test('the database of another app', () async {
      file.deleteSync();
      final other = await databaseFactoryFfi.openDatabase(file.path);
      await other.execute('CREATE TABLE recipe (id TEXT)');
      await other.close();
      await check();
    });
  });

  group('a missing file, with a copy from an update:', () {
    late String later;

    setUp(() async {
      final database = await openerFor(folder, layout: version3).open();
      later = await contents(database);
      await database.close();
    });

    /// The one thing that is different: nobody knows whether the backup was on.
    Future<void> expectAsked(JolokiloDatabase database) async {
      expect(await database.read.setting('backup'), {'on': false, 'ask': true});
      await database.write((writer) => writer.setSetting('backup', null));
    }

    Future<void> check({DatabaseFactory? factory}) async {
      final opener = openerFor(folder, layout: version3, factory: factory);
      final copy = opener.files.finishedCopies().single;
      final bytes = copy.readAsBytesSync();
      final there = filesIn(folder);
      await expectLater(
        opener.open(),
        throwsA(
          isA<DatabaseProblem>()
              .having((it) => it.kind, 'kind', DatabaseProblemKind.missing)
              .having((it) => it.copyMade, 'day', copy.lastModifiedSync()),
        ),
      );
      expect(filesIn(folder), there, reason: 'nothing new was made');

      await opener.takeNewestCopy();
      expect(copy.readAsBytesSync(), bytes);
      final database = await opener.open();
      await expectAsked(database);
      expect(await contents(database), later);
      await database.close();
      // It stays, beside the one from before the update of what took its place.
      expect(opener.files.finishedCopies().first.path, copy.path);
      expect(copy.readAsBytesSync(), bytes);
      expect(filesIn(copies), hasLength(2));

      // A second time it leaves what is there alone.
      final now = file.readAsBytesSync();
      await opener.takeNewestCopy();
      expect(file.readAsBytesSync(), now);
    }

    test('gone', () async {
      file.deleteSync();
      await check();
    });
    test('empty', () async {
      file.writeAsBytesSync([]);
      await check();
    });
    test('replaced by an empty database', () async {
      file.deleteSync();
      await (await databaseFactoryFfi.openDatabase(file.path)).close();
      await check(factory: AndroidLikeFactory());
    });

    test('a newest copy that is damaged is passed over', () async {
      File('${copies.path}/000002-version-2.db').writeAsStringSync('x' * 9000);
      file.deleteSync();
      final opener = openerFor(folder, layout: version3);
      final good = opener.files.finishedCopies().first
        ..setLastModifiedSync(DateTime(2026, 3, 4));
      await expectLater(
        opener.open(),
        throwsA(
          isA<DatabaseProblem>().having(
            (it) => it.copyMade,
            'day',
            good.lastModifiedSync(),
          ),
        ),
      );
      await opener.takeNewestCopy();
      final database = await opener.open();
      await expectAsked(database);
      expect(await contents(database), later);
      await database.close();
    });

    test('no copy can be read', () async {
      File('${copies.path}/000001-version-2.db').writeAsStringSync('x' * 9000);
      file.deleteSync();
      await expectLater(
        openerFor(folder).takeNewestCopy(),
        throwsA(
          isA<DatabaseProblem>().having(
            (it) => it.kind,
            'kind',
            DatabaseProblemKind.damaged,
          ),
        ),
      );
      expect(file.existsSync(), isFalse);
    });
  });

  test('a file that stays locked is not called damaged', () async {
    final other = await databaseFactoryFfi.openDatabase(
      file.path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await other.execute('BEGIN EXCLUSIVE');
    for (final layout in [jolokiloLayout, version3]) {
      await expectProblem(DatabaseProblemKind.busy, layout: layout);
    }
    await other.execute('ROLLBACK');
    await other.close();
    await expectAsBefore();
  }, timeout: const Timeout(Duration(minutes: 3)));

  group('a part beside the app', () {
    Future<void> expectOpenAppFirst(Layout layout) => expectLater(
      openerFor(folder, layout: layout).openBeside(),
      throwsA(
        isA<DatabaseProblem>().having(
          (it) => it.kind,
          'kind',
          DatabaseProblemKind.openAppFirst,
        ),
      ),
    );

    test('never makes or updates a database', () async {
      final bytes = file.readAsBytesSync();
      await expectOpenAppFirst(version3);
      expect(file.readAsBytesSync(), bytes);
      file.deleteSync();
      await expectOpenAppFirst(jolokiloLayout);
      expect(filesIn(folder), isEmpty);
    });
  });

  test('ten years of training open quickly', () async {
    final database = await openerFor(folder).open();
    await database.write((writer) async {
      // 1500 workouts with 6 exercises and 4 sets each.
      await writer.run(
        '''
WITH RECURSIVE n (i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1500)
INSERT INTO workout (id, state, started_utc_ms, started_offset_min, started_day,
  ended_utc_ms, ended_offset_min, ended_day)
SELECT 'big' || i, 'finished', i, 0, '2020-01-01', i, 0, '2020-01-01' FROM n''',
      );
      await writer.run('''
WITH RECURSIVE n (i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 6)
INSERT INTO workout_exercise (id, workout_id, exercise_name, kind, position)
SELECT workout.id || '-' || i, workout.id, 'Squat', 'weight_reps', i
FROM workout, n WHERE workout.id LIKE 'big%' ''');
      await writer.run(
        '''
WITH RECURSIVE n (i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 4)
INSERT INTO logged_set (id, workout_exercise_id, position, weight_g, reps,
  is_warmup, logged_from, logged_utc_ms, logged_offset_min, logged_day)
SELECT hex(randomblob(16)), workout_exercise.id, i, 100000, 8, 0, 'app', 1, 0,
  '2020-01-01' FROM workout_exercise, n WHERE workout_exercise.id LIKE 'big%' ''',
      );
    });
    await database.close();
    final time = Stopwatch()..start();
    await (await openerFor(folder).open()).close();
    // A phone is several times slower than this computer.
    printOnFailure('${time.elapsed}, ${file.lengthSync()} bytes');
    expect(time.elapsedMilliseconds, lessThan(1000));
  });
}
