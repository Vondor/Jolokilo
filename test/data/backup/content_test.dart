// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/content.dart';
import 'package:jolokilo/data/columns.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../support.dart';
import 'support.dart';

void main() {
  late Directory folder;
  late JolokiloDatabase database;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
    // The tests write often; no power cut has to be survived here.
    await database.read.sql('PRAGMA synchronous = OFF');
    await fill(database);
    await finishWorkout(database);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  test('every table is looked at, or left out on purpose', () {
    expect(
      {for (final it in contentParts) it.table, ...notInContent},
      {for (final it in recordTables) it.name},
    );
  });

  Future<BackupContent> content() => readContent(database.read);

  test('every column of every row changes it, and changing it back gives the '
      'same again', () async {
    final before = await content();
    expect(await content(), before);
    // Without the rules of the tables, so that each can hold anything.
    await database.read.sql('PRAGMA foreign_keys = OFF');
    await database.read.sql('DROP INDEX folder_only_one_current');
    await database.read.sql('PRAGMA ignore_check_constraints = ON');
    for (final (:table, :where) in contentParts) {
      final rows = await database.read.sql(
        'SELECT rowid AS _row, * FROM $table WHERE ${where ?? '1'}',
      );
      expect(rows, isNotEmpty, reason: table);
      for (final Row(:columns) in [rows.first, rows.last]) {
        for (final column in columns.keys) {
          // These say whether it is looked at, or tie it to its table.
          if (column == '_row' || column == 'state') continue;
          Future<void> set(Object? value) => database.write(
            (it) => it.run('UPDATE $table SET $column = ? WHERE rowid = ?', [
              value,
              columns['_row'],
            ]),
          );
          final old = columns[column];
          await set(old is int ? 1 - old : '$old.');
          expect(await content(), isNot(before), reason: '$table.$column');
          await set(old);
          expect(await content(), before, reason: '$table.$column');
        }
      }
    }
  });

  test('nothing, 0 and an empty text are three things', () async {
    final set = (await database.read.sql(
      'SELECT id FROM logged_set WHERE reps IS NOT NULL LIMIT 1',
    )).single.columns['id'];
    final seen = <BackupContent>{};
    Future<void> store(String column, Object? value) => database.write(
      (it) => it.run('UPDATE logged_set SET $column = ? WHERE id = ?', [
        value,
        set,
      ]),
    );
    for (final weight in [null, 0]) {
      for (final note in [null, '', '0', 'NULL', "''", ',', "','"]) {
        await store('weight_g', weight);
        await store('note', note);
        seen.add(await content());
      }
    }
    expect(seen, hasLength(14));
  });

  /// Plan `new` with six exercises that differ only in their name.
  Future<List<String>> sixInAPlan() => database.write((writer) async {
    await writer.add(
      Plans.table,
      Plan(
        id: 'new',
        folderId: null,
        name: 'New',
        position: 9,
        created: DateTime.utc(2026, 12),
      ),
    );
    final ids = [for (var i = 0; i < 6; i++) 'n$i'];
    for (final (index, id) in ids.indexed) {
      await writer.add(
        Exercises.table,
        Exercise(id: 'x$id', ownName: id, kind: ExerciseKind.reps),
      );
      await writer.add(
        PlanExercises.table,
        PlanExercise(
          id: id,
          planId: 'new',
          exerciseId: 'x$id',
          position: index,
          sets: 3,
          target: Effort(reps: 8),
          restSeconds: 90,
        ),
      );
    }
    return ids;
  });

  test('each of the 720 orders of six exercises is another one', () async {
    final ids = await sixInAPlan();
    Iterable<List<String>> orders(List<String> of) sync* {
      if (of.isEmpty) yield [];
      for (final first in of) {
        for (final rest in orders([...of]..remove(first))) {
          yield [first, ...rest];
        }
      }
    }

    final seen = <BackupContent>{};
    for (final order in orders(ids)) {
      await database.write((writer) async {
        for (final (index, id) in order.indexed) {
          await writer.run(
            'UPDATE plan_exercise SET position = ? WHERE id = ?',
            [index, id],
          );
        }
      });
      seen.add(await content());
    }
    expect(seen, hasLength(720));
  });

  test('numbers that change places between rows and columns', () async {
    final ids = await sixInAPlan();
    const columns = ['position', 'sets', 'weight_g', 'reps', 'rest_s'];
    Future<void> store(List<int> cells) => database.write((writer) async {
      for (final (index, id) in ids.indexed) {
        final from = index * columns.length;
        await writer.run(
          'UPDATE plan_exercise SET '
          '${columns.map((it) => '$it = ?').join(', ')} WHERE id = ?',
          [...cells.sublist(from, from + columns.length), id],
        );
      }
    });
    final cells = [for (var i = 0; i < 30; i++) i + 1];
    await store(cells);
    final seen = {await content()};
    var tries = 1;
    for (var a = 0; a < cells.length; a++) {
      for (var b = a + 1; b < cells.length; b++) {
        await store(
          [...cells]
            ..[a] = cells[b]
            ..[b] = cells[a],
        );
        seen.add(await content());
        tries++;
      }
    }
    expect(seen, hasLength(tries));
  });

  /// Workout `many` with [count] sets of 50 kg.
  Future<void> addSets(int count) => database.write((writer) async {
    await writer.run(
      "INSERT INTO workout SELECT 'many', plan_id, folder_id, plan_name, "
      'folder_name, state, note, started_utc_ms, started_offset_min, '
      'started_day, NULL, NULL, ended_utc_ms, ended_offset_min, ended_day '
      "FROM workout WHERE state = 'finished' LIMIT 1",
    );
    await writer.add(
      WorkoutExercises.table,
      WorkoutExercise(
        id: 'many',
        workoutId: 'many',
        exerciseId: null,
        exerciseName: 'Press',
        kind: ExerciseKind.values.first,
        position: 0,
      ),
    );
    await writer.run(
      'WITH RECURSIVE n(i) AS '
      '(SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < ?) '
      'INSERT INTO logged_set (id, workout_exercise_id, position, weight_g, '
      'reps, is_warmup, logged_from, logged_utc_ms, logged_offset_min, '
      "logged_day) SELECT printf('many%028d', i), 'many', i, 50000, 8, 0, "
      "'app', 1796144400000, 60, '2026-12-01' FROM n",
      [count],
    );
  });

  test('corrections that cancel each other out', () async {
    // More than one step of reading.
    await addSets(600);
    Future<void> correct(Map<int, int> changes, {int by = 1}) =>
        database.write((writer) async {
          for (final MapEntry(:key, :value) in changes.entries) {
            await writer.run(
              'UPDATE logged_set SET weight_g = weight_g + ? '
              "WHERE workout_exercise_id = 'many' AND position = ?",
              [value * by, key],
            );
          }
        });
    final before = await content();
    final random = Random(76);
    for (var round = 0; round < 60; round++) {
      final first = 1 + random.nextInt(590);
      final changes = round == 0 ? {1: 2500, 2: -5000, 3: 2500} : <int, int>{};
      if (round > 0) {
        // Any number of them whose sum is 0, the last one evens it out.
        var sum = 0;
        for (var i = random.nextInt(8); i >= 0; i--) {
          final by = 500 * (1 + random.nextInt(8));
          changes[first + i] = random.nextBool() ? by : -by;
          sum += changes[first + i]!;
        }
        changes[first + 9] = -sum;
      }
      await correct(changes);
      expect(await content(), isNot(before), reason: '$changes');
      await correct(changes, by: -1);
      expect(await content(), before, reason: '$changes');
    }
  });

  test('a row less, one more, and one twice', () async {
    await addSets(501);
    final seen = {await content()};
    for (final position in [501, 500, 1, 250]) {
      await database.write(
        (it) => it.run(
          "DELETE FROM logged_set WHERE workout_exercise_id = 'many' "
          'AND position = ?',
          [position],
        ),
      );
      seen.add(await content());
    }
    expect(seen, hasLength(5));
  });

  test('years of data: quick, and others get their turn meanwhile', () async {
    await addSets(48000);
    await content();
    final total = Stopwatch()..start();
    var longest = Duration.zero;
    final step = Stopwatch()..start();
    final beat = Timer.periodic(const Duration(milliseconds: 1), (_) {
      if (step.elapsed > longest) longest = step.elapsed;
      step.reset();
    });
    await content();
    total.stop();
    beat.cancel();
    printOnFailure('${total.elapsed}, longest wait $longest');
    // Many times what it takes, for a busy computer.
    expect(total.elapsed, lessThan(const Duration(seconds: 5)));
    expect(longest, lessThan(const Duration(milliseconds: 500)));
  });

  test('settings and what belongs to the phone are nothing new', () async {
    final before = await readContent(database.read);
    await database.write((it) => it.setSetting('look', 'dark'));
    expect(await readContent(database.read), before);
  });
}
