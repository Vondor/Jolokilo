// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/content.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';

import '../support.dart';
import 'support.dart';

void main() {
  late Directory folder;
  late JolokiloDatabase database;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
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

  test('every column that is looked at changes it, and changing it back '
      'gives the same again', () async {
    final before = await readContent(database.read);
    expect(await readContent(database.read), before);
    for (final (:table, :where, :numbers, :words) in contentParts) {
      final rows = await database.read.sql(
        'SELECT rowid AS r, * FROM $table WHERE ${where ?? '1'} LIMIT 1',
      );
      expect(rows, isNotEmpty, reason: table);
      final row = rows.single.columns;
      for (final column in [...numbers, ...words]) {
        expect(row, contains(column), reason: table);
      }
      // One of each that no rule of the table or link ties to others.
      const free = {
        'exercise': 'equipment',
        'exercise_muscle': 'muscle',
        'folder': 'name',
        'plan': 'times_per_week',
        'plan_exercise': 'weight_g',
        'workout': 'note',
        'workout_exercise': 'note',
        'logged_set': 'weight_g',
        'cardio_entry': 'note',
        'body_part': 'position',
        'measurement': 'value',
        'progress_test': 'result',
        'progress_answer': 'answer',
        'careful_with': 'region',
      };
      final column = free[table]!;
      Future<void> set(Object? value) => database.write(
        (it) => it.run('UPDATE $table SET $column = ? WHERE rowid = ?', [
          value,
          row['r'],
        ]),
      );
      await set(numbers.contains(column) ? 77 : 'something else');
      expect(await readContent(database.read), isNot(before), reason: table);
      await set(row[column]);
      expect(await readContent(database.read), before, reason: table);
    }
  });

  test('two sets that change places are something new', () async {
    final before = await readContent(database.read);
    await database.write(
      (it) => it.run(
        'UPDATE logged_set SET weight_g = weight_g + '
        'CASE rowid WHEN (SELECT min(rowid) FROM logged_set) THEN 500 '
        'WHEN (SELECT max(rowid) FROM logged_set) THEN -500 ELSE 0 END',
      ),
    );
    expect(await readContent(database.read), isNot(before));
  });

  test('settings and what belongs to the phone are nothing new', () async {
    final before = await readContent(database.read);
    await database.write((it) => it.setSetting('look', 'dark'));
    expect(await readContent(database.read), before);
  });
}
