// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/columns.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support.dart';

void main() {
  late Directory folder;
  late JolokiloDatabase database;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<List<String>> names(String sql) async => [
    for (final row in await database.read.sql(sql))
      row.columns.values.first! as String,
  ];
  Future<List<String>> columnsOf(String table) async => [
    for (final row in await database.read.sql('PRAGMA table_info($table)'))
      row.columns['name']! as String,
  ];
  const tables = "SELECT name FROM sqlite_master WHERE type = 'table'";

  test('every record is read back as it was stored', () async {
    final records = sampleRecords();
    await fill(database);
    for (final table in recordTables) {
      final stored = await database.read.all(
        table,
        bin: Bin.included,
        orderBy: 'rowid',
      );
      expect(
        [for (final record in stored) table.columnsOf(record)],
        [for (final record in records[table]!) table.columnsOf(record)],
        reason: table.name,
      );
    }
  });

  test('the records know every table and column of the file', () async {
    expect(
      await names(tables),
      unorderedEquals([
        for (final table in recordTables) table.name,
        'setting',
      ]),
    );
    final records = sampleRecords();
    for (final table in recordTables) {
      final known = [for (final it in records[table]!) table.columnsOf(it)];
      expect(
        known.first.keys,
        unorderedEquals(await columnsOf(table.name)),
        reason: table.name,
      );
      // And the made-up records use every one of them, so that the test above
      // proves something.
      for (final column in known.first.keys) {
        if (column == 'deleted_with') continue; // most stand alone
        expect(
          known.any((columns) => columns[column] != null),
          isTrue,
          reason: '${table.name}.$column is always empty',
        );
      }
    }
  });

  test('docs/DATA_FORMAT.md describes every table and column', () async {
    final text = File('docs/DATA_FORMAT.md').readAsStringSync();
    for (final table in await names(tables)) {
      final start = text.indexOf('\n### `$table`');
      expect(start, isNonNegative, reason: '$table has no section');
      final section = text.substring(start + 5).split('\n#').first;
      for (var column in await columnsOf(table)) {
        // Moments and the bin are described once, for all tables.
        column = column
            .replaceFirst(RegExp(r'_(offset_min|day)$'), '')
            .replaceFirst(RegExp(r'_utc_ms$'), '');
        if (column == 'deleted' || column == 'deleted_with') {
          expect(section, contains('**Bin**'), reason: table);
        } else {
          expect(section, contains('`$column'), reason: '$table.$column');
        }
      }
    }
  });

  for (var version = 1; version <= jolokiloLayout.version; version++) {
    test('version $version is the one that was given out', () async {
      // From the first build a person uses, this file and the layout may never
      // change again. Until then: delete the file, run this test, look at it.
      final file = File('test/data/version_$version.sql');
      final then = Directory.systemTemp.createTempSync('jolokilo');
      addTearDown(() => then.deleteSync(recursive: true));
      final old = await openerFor(
        then,
        layout: Layout([...jolokiloLayout.migrations.take(version)]),
      ).open();
      final statements = [
        for (final row in await old.read.sql(
          'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL ORDER BY rowid',
        ))
          row.columns['sql'],
      ];
      await old.close();
      final now = '${statements.join(';\n\n')};\n';
      if (!file.existsSync()) file.writeAsStringSync(now);
      expect(now, file.readAsStringSync());
    });
  }

  test('foreign keys are on and the file says whose it is', () async {
    Future<Object?> pragma(String name) async =>
        (await database.read.sql('PRAGMA $name')).single.columns.values.single;
    expect(await pragma('foreign_keys'), 1);
    expect(await pragma('user_version'), jolokiloLayout.version);
    expect(await pragma('application_id'), 0x4A4F4C4F);
    expect(await pragma('synchronous'), 2);
    await expectLater(
      database.write(
        (writer) => writer.add(
          PlanExercises.table,
          const PlanExercise(
            id: 'x',
            planId: 'nowhere',
            exerciseId: 'nothing',
            position: 0,
            sets: 1,
            target: Effort(),
            restSeconds: 0,
          ),
        ),
      ),
      throwsA(isA<DatabaseException>()),
    );
  });

  group('the file refuses', () {
    setUp(() => fill(database));

    Future<void> refuses(
      RecordTable<Object?> table,
      String key,
      Columns changes,
    ) => expectLater(
      database.write((writer) => writer.change(table, key, [changes])),
      throwsA(isA<DatabaseException>()),
      reason: '$changes',
    );

    test('a number with a decimal point, or below zero', () async {
      for (final table in recordTables) {
        final row = (await database.read.sql(
          'SELECT * FROM ${table.name} LIMIT 1',
        )).single.columns;
        for (final column in await database.read.sql(
          'PRAGMA table_info(${table.name})',
        )) {
          if (column.columns['type'] != 'INTEGER') continue;
          final name = column.columns['name']! as String;
          final key = row[table.key]! as String;
          await refuses(table, key, {name: 82.5});
          await refuses(table, key, {name: 'many'});
          if (!name.contains(RegExp('utc_ms|offset_min'))) {
            await refuses(table, key, {name: -1});
          }
        }
      }
    });

    test('a day that is none, and half a moment', () async {
      await refuses(CarefulWiths.table, 'g1', {'since_day': '1.12.2026'});
      await refuses(Workouts.table, 'w1', {'started_day': ''});
      await refuses(ProgressTests.table, 't1', {'ended_day': null});
    });

    test('two current folders and two running workouts', () async {
      await refuses(Folders.table, 'f2', {
        ...Folders.isCurrent(true),
        ...Folders.deletion(null),
      });
      await refuses(Workouts.table, 'w1', {
        ...Workouts.ended(null),
        ...Workouts.deletion(null),
      });
    });

    test('the same set twice, but not one in the bin', () async {
      LoggedSet second(String id, int position) => LoggedSet(
        id: id,
        workoutExerciseId: 'we2',
        position: position,
        done: const Effort(seconds: 41),
        logged: berlin('2026-12-28T17:05:01'),
        from: LoggedFrom.notification,
      );
      await expectLater(
        database.write((it) => it.add(LoggedSets.table, second('s4', 1))),
        throwsA(isA<DatabaseException>()),
      );
      await database.write((it) => it.add(LoggedSets.table, second('s4', 2)));
    });

    test('two goals for the same set, and one with no owner', () async {
      const goal = SetGoal('pe1', 1, Effort(reps: 5));
      const nowhere = SetGoal('nowhere', 1, Effort(reps: 5));
      for (final table in [SetGoalRows.ofPlans, SetGoalRows.ofWorkouts]) {
        for (final it in [goal, nowhere]) {
          final owner = it == goal && table == SetGoalRows.ofWorkouts
              ? const SetGoal('we1', 1, Effort(reps: 5))
              : it;
          await expectLater(
            database.write((writer) => writer.add(table, owner)),
            throwsA(isA<DatabaseException>()),
          );
        }
        final owner = table == SetGoalRows.ofPlans ? 'pe1' : 'we1';
        await refuses(table, owner, {'position': 0});
        await refuses(table, owner, {'duration_s': 5, 'reps': 5});
      }
    });

    test('erasing an exercise that a plan still uses', () async {
      await expectLater(
        database.write((it) => it.erase(Exercises.table, 'e1')),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  test('erasing plan, folder and exercise leaves the workout alone', () async {
    await fill(database);
    Future<List<Columns>> workout() async {
      final found = <Columns>[];
      for (final table in <RecordTable<Object?>>[
        Workouts.table,
        WorkoutExercises.table,
        MuscleUses.ofWorkouts,
        SetGoalRows.ofWorkouts,
        LoggedSets.table,
      ]) {
        final records = await database.read.all(
          table,
          bin: Bin.included,
          orderBy: '1, 2',
        );
        found.addAll(records.map(table.columnsOf));
      }
      return found;
    }

    final before = await workout();
    await database.write((writer) async {
      await writer.erase(Plans.table, 'p1');
      await writer.erase(Folders.table, 'f1');
      await writer.erase(Exercises.table, 'bench_press');
    });
    // The goals of the plan's sets went with it.
    expect(await database.read.all(SetGoalRows.ofPlans), isEmpty);
    const links = ['plan_id', 'folder_id', 'exercise_id'];
    expect(await workout(), [
      for (final columns in before)
        {
          for (final MapEntry(:key, :value) in columns.entries)
            key: links.contains(key) ? null : value,
        },
    ]);
  });

  test('erasing a workout takes the goals of its sets along', () async {
    await fill(database);
    await database.write((it) => it.erase(Workouts.table, 'w1'));
    expect(
      {
        for (final it in await database.read.all(SetGoalRows.ofWorkouts))
          it.ownerId,
      },
      {'we2'},
    );
    expect(await database.read.all(SetGoalRows.ofPlans), hasLength(7));
  });
}
