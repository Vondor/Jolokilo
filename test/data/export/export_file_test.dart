// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/columns.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/export/export_lists.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../bin/support.dart';
import '../support.dart';

typedef Json = Map<String, Object?>;

void main() {
  late Directory folder;
  late File file;
  late JolokiloDatabase database;
  final exercises = ExerciseList.parse(
    File(ExerciseList.asset).readAsStringSync(),
  );

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    file = File('${folder.path}/export.json');
    database = await openerFor(folder).open();
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<ExportCounts> write() => writeExport(
    database,
    file: file,
    exercises: exercises,
    language: 'de',
    now: DateTime(2026, 12, 29, 7, 30),
  );
  Json read() => jsonDecode(file.readAsStringSync()) as Json;
  List<Json> list(Json from, String name) =>
      (from[name]! as List<Object?>).cast();
  List<Json> everywhere(Json export, String name) => [
    ...list(export, name),
    if ((export['bin']! as Json).containsKey(name))
      ...list(export['bin']! as Json, name),
  ];

  test('every value of every table comes back out of the file', () async {
    await fill(database);
    await write();
    final export = read();

    final tables = await database.read.sql(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    expect(
      {
        for (final list in exportLists) list.table,
        'exercise_muscle', // in "exercises"
        'workout_exercise_muscle', // in "workout_exercises"
        'setting',
      },
      {for (final row in tables) row.columns['name']},
    );

    for (final it in exportLists) {
      final stored = await database.read.sql(
        'SELECT * FROM ${it.table} ORDER BY 1, 2',
      );
      expect(stored, isNotEmpty);
      final units = {
        for (final part in everywhere(export, 'body_parts'))
          part['id']: part['unit'],
      };
      final written = [
        for (final entry in everywhere(export, it.name))
          _asStored(entry, stored.first.columns.keys, units),
      ]..sort((a, b) => _start(a).compareTo(_start(b)));
      expect(written, [
        for (final Row(:columns) in stored) columns,
      ], reason: it.name);
    }

    for (final (table, name) in [
      (MuscleUses.ofExercises, 'exercises'),
      (MuscleUses.ofWorkouts, 'workout_exercises'),
    ]) {
      expect(
        [
          for (final entry in everywhere(export, name))
            for (final muscle in (entry['muscles']! as Json).entries)
              '${entry['id']} ${muscle.key} ${muscle.value}',
        ],
        unorderedEquals([
          for (final it in await database.read.all(table))
            '${it.ownerId} ${it.muscle.stored} ${it.role.stored}',
        ]),
      );
    }
    expect(export['settings'], {'language': 'pl'});
  });

  test('the counts are those of the file, and the bin is apart', () async {
    await fill(database);
    final counts = await write();
    final before = await countForExport(database.read);
    final export = read();
    expect(counts.plans, 1);
    expect(counts.plans, list(export, 'plans').length);
    expect(
      counts.workouts,
      list(export, 'workouts').length + list(export, 'cardio').length,
    );
    expect(list(export, 'cardio'), isNotEmpty);
    expect(counts.measurements, list(export, 'measurements').length);
    // The day of the cardio.
    expect(counts.firstWorkoutDay, '2026-12-26');
    expect(before.plans, counts.plans);
    expect(before.workouts, counts.workouts);
    expect(before.measurements, counts.measurements);
    expect(before.firstWorkoutDay, counts.firstWorkoutDay);
    expect(export['counts'], {
      for (final it in exportLists) it.name: list(export, it.name).length,
    });

    // The workout in the bin took its exercise and its set along.
    final bin = export['bin']! as Json;
    List<Object?> ids(Json from, String name) => [
      for (final it in list(from, name)) it['id'],
    ];
    expect(ids(bin, 'workouts'), ['w1']);
    expect(ids(bin, 'workout_exercises'), ['we1']);
    expect(ids(bin, 'sets'), ['s1', 's3']);
    expect(ids(export, 'sets'), ['s2']);
    expect(list(export, 'sets').single.keys, isNot(contains('deleted_at')));
    expect(list(bin, 'plans').single['deleted_with'], 'f2');
    // So did what was planned for each of its sets.
    Set<Object?> owners(Json from, String name, String key) => {
      for (final it in list(from, name)) it[key],
    };
    const ofWorkouts = ('workout_set_goals', 'workout_exercise_id');
    expect(owners(bin, ofWorkouts.$1, ofWorkouts.$2), {'we1'});
    expect(owners(export, ofWorkouts.$1, ofWorkouts.$2), {'we2'});
    expect(owners(export, 'plan_set_goals', 'plan_exercise_id'), {
      'pe1',
      'pe2',
    });
  });

  test('values are written as docs/EXPORT_FORMAT.md says', () async {
    await fill(database);
    await write();
    final export = read();
    expect(export['format'], 'jolokilo-export');
    expect(export['format_version'], 1);
    expect(export['exported_at'], startsWith('2026-12-29T07:30:00.000'));
    final bin = export['bin']! as Json;
    expect(list(bin, 'workouts').single, {
      'id': 'w1',
      'plan_id': 'p1',
      'folder_id': 'f1',
      'plan_name': 'Push',
      'folder_name': 'Push Pull Legs',
      'state': 'finished',
      'note': 'Late, but good',
      'started_at': '2026-12-24T23:50:00.000+01:00',
      'deleted_at': '2026-12-25T09:00:00.000Z',
      'deleted_with': null,
      'ended_at': '2026-12-25T00:40:00.250+01:00',
    });
    expect(list(export, 'exercises').first, {
      'id': 'bench_press',
      'own_name': null,
      'kind': 'weight_reps',
      'equipment': 'barbell',
      'check_state': 'guess',
      'muscles': {'chest': 'main', 'triceps': 'helping'},
      'name': 'Bankdrücken',
    });
    expect(list(export, 'measurements').single['value_g'], 80950);
    expect(list(bin, 'measurements').single['value_mm'], 385);
  });

  test('times west of Greenwich and with odd minutes', () {
    final time = DateTime.utc(2026, 12, 24, 1, 15);
    expect(isoTime(time, -210), '2026-12-23T21:45:00.000-03:30');
    expect(isoTime(time, 345), '2026-12-24T07:00:00.000+05:45');
    expect(isoTime(time, 0), '2026-12-24T01:15:00.000+00:00');
    expect(isoTime(time, null), '2026-12-24T01:15:00.000Z');
  });

  test('every column with yes or no is known', () async {
    final tables = await database.read.sql(
      "SELECT sql FROM sqlite_master WHERE type = 'table'",
    );
    final flags = {
      for (final row in tables)
        for (final match in RegExp(
          r'(\w+) IN \(0, 1\)',
        ).allMatches(row.columns['sql']! as String))
          match[1],
    };
    expect(exportFlags, flags);
  });

  test('docs/EXPORT_FORMAT.md names every list and field', () async {
    await fill(database);
    await write();
    final export = read();
    final text = File('docs/EXPORT_FORMAT.md').readAsStringSync();
    for (final field in export.keys) {
      expect(text, contains('`$field`'));
    }
    for (final it in exportLists) {
      final start = text.indexOf('\n### `${it.name}`');
      expect(start, isNonNegative, reason: '${it.name} has no section');
      final section = text.substring(start + 5).split('\n#').first;
      for (final field in everywhere(export, it.name).first.keys) {
        if (field.startsWith('deleted_')) continue; // described once for all
        expect(section, contains('`$field`'), reason: '${it.name}.$field');
      }
    }
  });

  test(
    'names with signs that mean something elsewhere stay as they are',
    () async {
      const names = [
        'Push, pull; legs',
        'The "heavy" one',
        "It's",
        'Two\nlines\r\nand\ta tab',
        '💪🏽 Beine 🏳️‍🌈',
        '=1+1',
        '=HYPERLINK("http://example.com","x")',
        '+49',
        '-5',
        '@SUM(A1)',
        r'back\slash and /',
        '\u2028\u0001 ]}',
        'Żółć ß 漢字',
      ];
      await database.write((writer) async {
        for (final (i, name) in names.indexed) {
          await writer.add(
            Folders.table,
            Folder(id: 'f$i', name: name, position: i),
          );
        }
        await writer.setSetting('odd', {'=a,"b"': names});
        await writer.run("INSERT INTO setting VALUES ('broken', '{not json')");
      });
      await write();
      expect([for (final it in list(read(), 'folders')) it['name']], names);
      expect(read()['settings'], {
        'odd': {'=a,"b"': names},
        'broken': '{not json',
      });
      // One entry per line, so a line break in a name must not start a new one.
      expect(
        file.readAsLinesSync().where((line) => line.contains('"position":')),
        hasLength(names.length),
      );
    },
  );

  test('something this version does not know does not stop it', () async {
    await fill(database);
    await database.write(
      (writer) => writer.run(
        "UPDATE logged_set SET logged_from = 'smart_ring' WHERE id = 's2'",
      ),
    );
    await write();
    expect(list(read(), 'sets').single['logged_from'], 'smart_ring');
  });

  test('of what the bin erased nothing is in the file, and the time in the bin '
      'is no setting', () async {
    await addTraining(database);
    final clock = Clock(today);
    final bin = BinStore(database, now: clock.call);
    await PlanStore(database, now: clock.call).binPlan('arms');
    await bin.empty(await bin.read());
    await PlanStore(database, now: clock.call).binPlan('push');
    await bin.look();
    await write();
    final export = read();
    final inBin = export['bin']! as Json;
    expect([for (final it in list(export, 'plans')) it['id']], ['chest']);
    expect([for (final it in list(inBin, 'plans')) it['id']], ['push']);
    expect(export['settings'], isEmpty);
    // The workouts still say what they were.
    expect([
      for (final it in list(export, 'workouts')) it['plan_name'],
    ], containsAll(['Push', 'Chest', 'Arms']));
  });

  test('without any training the file is still whole', () async {
    final counts = await write();
    expect(counts.plans + counts.workouts + counts.measurements, 0);
    expect(counts.firstWorkoutDay, isNull);
    expect(list(read(), 'workouts'), isEmpty);
    expect((read()['bin']! as Json)['workouts'], isEmpty);
  });

  group('after ten years of training', () {
    // 2,000 workouts with 6 exercises and 4 sets each.
    setUp(
      () => database.write((writer) async {
        String numbers(int count) =>
            'WITH RECURSIVE n (i) AS (SELECT 0 UNION ALL '
            'SELECT i + 1 FROM n WHERE i < ${count - 1}) ';
        await writer.run(
          'INSERT INTO workout (id, plan_name, state, started_utc_ms, '
          'started_offset_min, started_day, ended_utc_ms, ended_offset_min, '
          "ended_day) ${numbers(2000)} SELECT 'w' || i, 'Push', "
          "CASE i WHEN 1999 THEN 'running' ELSE 'finished' END, "
          "i * 1000, 60, '2016-12-01', "
          'CASE i WHEN 1999 THEN NULL ELSE i * 1000 + 1 END, '
          'CASE i WHEN 1999 THEN NULL ELSE 60 END, '
          "CASE i WHEN 1999 THEN NULL ELSE '2016-12-01' END FROM n",
        );
        await writer.run(
          'INSERT INTO workout_exercise (id, workout_id, exercise_name, kind, '
          "position) ${numbers(12000)} SELECT 'we' || i, 'w' || (i / 6), "
          "'Exercise ' || (i % 6), 'weight_reps', i % 6 FROM n",
        );
        await writer.run(
          'INSERT INTO workout_exercise_muscle ${numbers(24000)} '
          "SELECT 'we' || (i / 2), CASE i % 2 WHEN 0 THEN 'chest' "
          "ELSE 'triceps' END, 'main' FROM n",
        );
        await writer.run(
          'INSERT INTO logged_set (id, workout_exercise_id, position, '
          'weight_g, reps, is_warmup, logged_from, logged_utc_ms, '
          'logged_offset_min, logged_day) ${numbers(48000)} '
          "SELECT 's' || i, 'we' || (i / 4), i % 4 + 1, 82500, 8, 0, 'app', "
          "i * 1000, 60, '2016-12-01' FROM n",
        );
      }),
    );

    test('it is all there, and the app can draw in between', () async {
      final clock = Stopwatch()..start();
      var last = Duration.zero;
      var longest = Duration.zero;
      final timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
        final now = clock.elapsed;
        if (now - last > longest) longest = now - last;
        last = now;
      });
      final counts = await write();
      timer.cancel();
      printOnFailure('${clock.elapsed}, longest stop $longest');
      expect(counts.workouts, 2000);
      // A picture of the screen is due every 16 ms. That is reached on this
      // computer; the test only has to notice when everything is done in one
      // go, which takes far longer than this.
      expect(longest, lessThan(const Duration(milliseconds: 250)));

      final export = read();
      expect(list(export, 'sets'), hasLength(48000));
      expect({
        for (final set in list(export, 'sets')) set['id'],
      }, hasLength(48000));
      expect(list(export, 'workout_exercises'), hasLength(12000));
      expect(list(export, 'workout_exercises').last['muscles'], hasLength(2));
    });

    test('a set logged meanwhile, here or by the notification, is either in it '
        'with its rest or not at all, and nobody loses it', () async {
      final beside = await openerFor(folder).openBeside();
      addTearDown(beside.close);
      Future<void> logSet(JolokiloDatabase by, int i) => by.write((
        writer,
      ) async {
        await writer.run(
          'INSERT INTO logged_set (id, workout_exercise_id, position, reps, '
          'is_warmup, logged_from, logged_utc_ms, logged_offset_min, '
          "logged_day) VALUES ('new$i', 'we11999', ${5 + i}, 8, 0, 'app', 1, "
          "60, '2026-12-29')",
        );
        await writer.run('DELETE FROM running_rest');
        await writer.run(
          "INSERT INTO running_rest VALUES ('w1999', 'new$i', 1, 2)",
        );
      });

      await logSet(database, 0);
      final writing = write();
      var isWritten = false;
      unawaited(writing.then((_) => isWritten = true));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final logging = [logSet(beside, 1), logSet(database, 2)];
      expect(isWritten, isFalse, reason: 'too late to prove anything');
      await writing;
      await Future.wait(logging);

      final export = read();
      final rest = list(export, 'running_rests').single;
      expect([
        for (final set in list(export, 'sets')) set['id'],
      ], contains(rest['logged_set_id']));
      final newSets = [
        for (final set in list(export, 'sets'))
          if ('${set['id']}'.startsWith('new')) set['id'],
      ];
      expect(newSets.last, rest['logged_set_id']);
      expect(
        await database.read.sql(
          "SELECT id FROM logged_set WHERE id LIKE 'new%'",
        ),
        hasLength(3),
      );
    });
  });

  test('a full phone is an error, not a short file', () async {
    // Linux has a file that is always full.
    await expectLater(
      writeExport(
        database,
        file: File('/dev/full'),
        exercises: exercises,
        language: 'en',
        now: DateTime(2026),
      ),
      throwsA(
        isA<FileSystemException>().having(
          (error) => error.osError?.errorCode,
          'code',
          28,
        ),
      ),
    );
    // And the database can be used as before.
    await fill(database);
  }, skip: Platform.isLinux ? false : 'needs /dev/full');
}

/// Id and place; what has no id of its own is not known by its first value.
String _start(Columns row) => '${row.values.take(2).toList()}';

/// The way back from an entry to the row it was made from, as a reading
/// program would go it by docs/EXPORT_FORMAT.md.
Columns _asStored(
  Json entry,
  Iterable<String> columns,
  Map<Object?, Object?> units,
) => {
  for (final column in columns)
    column: () {
      final moment = RegExp(r'^(.+)_(utc_ms|offset_min|day)$')
          .firstMatch(column);
      if (moment != null && !entry.containsKey(column)) {
        final time = entry['${moment[1]}_at'] as String?;
        if (time == null) return null;
        return switch (moment[2]!) {
          'utc_ms' => DateTime.parse(time).millisecondsSinceEpoch,
          'day' => time.substring(0, 10),
          _ => () {
            final [hours, minutes] = time
                .substring(time.length - 5)
                .split(':')
                .map(int.parse)
                .toList();
            final offset = hours * 60 + minutes;
            return time[time.length - 6] == '-' ? -offset : offset;
          }(),
        };
      }
      if (column == 'value') {
        return entry['value_${units[entry['body_part_id']]}'];
      }
      if (column == 'deleted_with') return entry[column];
      expect(entry, contains(column));
      return switch (entry[column]) {
        true => 1,
        false => 0,
        final value => value,
      };
    }(),
};
