// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/columns.dart';
import 'package:jolokilo/data/progress/progress_queries.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/exercise_progress.dart';
import 'package:jolokilo/domain/progress/questions.dart';
import 'package:jolokilo/domain/progress/trend.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';

import '../../features/progress/samples.dart';
import '../../support/services.dart';

void main() {
  late Directory folder;
  late AppServices services;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder);
  });
  tearDown(() async {
    await services.database.close();
    folder.deleteSync(recursive: true);
  });

  Future<List<ExerciseGlance>> all() async =>
      services.database.progressOfAll(await services.exerciseList, now: today);
  Future<ExerciseProgress> one(String id) async => (await services.database
      .progressOf(id, await services.exerciseList, now: today))!;

  test('the list says the same as the page of each exercise', () async {
    await services.database.write(fillAll);
    final list = await all();
    expect(list.map((it) => it.exercise.id), [
      'squat',
      'bench_press',
      'lat_pulldown',
      'dips',
      'romanian_deadlift',
      'leg_curl',
      'own',
      'plank',
    ]);
    for (final it in list) {
      final page = await one(it.exercise.id);
      expect(it.trend.state, page.trend.state);
      expect(it.missing, page.trend.missing);
      expect(it.trend.percent, page.trend.percent);
      expect(it.lastDay, page.values.last.day);
    }
    final states = {for (final it in list) it.exercise.id: it.trend.state};
    expect(states['squat'], TrendState.rising);
    expect(states['bench_press'], TrendState.flat);
    expect(states['romanian_deadlift'], TrendState.falling);
    final missing = {for (final it in list) it.exercise.id: it.missing};
    expect(missing['leg_curl'], Missing.workouts);
    expect(missing['dips'], Missing.hiddenLoad);
    expect(missing['own'], Missing.direction);
    expect(missing['plank'], Missing.recentWorkouts);
  });

  test(
    'the bin, warm-ups, a running workout and the future: left out',
    () async {
      await services.database.write((writer) async {
        await train(writer, 'squat', const [
          (5, 100, 5),
          (4, 200, 5), // bin
          (3, 300, 5), // running
          (-3, 400, 5), // future
        ], sets: 3);
        await writer.change(Workouts.table, 'squat.1', [
          Workouts.deletion(Deletion(today.utc)),
        ]);
        await writer.change(Workouts.table, 'squat.2', [Workouts.ended(null)]);
        await writer.change(LoggedSets.table, 'squat.0.1', [
          LoggedSets.done(const Effort(weightGrams: 500000, reps: 5)),
          LoggedSets.warmupByUser(true),
        ]);
        await writer.change(LoggedSets.table, 'squat.0.2', [
          LoggedSets.done(const Effort(weightGrams: 600000, reps: 5)),
          LoggedSets.deletion(Deletion(today.utc)),
        ]);
      });
      final page = await one('squat');
      expect(page.values.single.best.weightGrams, 100000);
      expect(page.setsIn(ProgressSpan.months), {
        SetWord.maxStrength: 1,
        SetWord.muscleBuilding: 0,
        SetWord.endurance: 0,
      });
      expect((await all()).single.lastDay, page.values.single.day);
    },
  );

  test('nothing trained, only a warm-up, and an exercise in the bin', () async {
    expect(await all(), isEmpty);
    await services.database.write((writer) async {
      await train(writer, 'squat', const [(1, 100, 5)], sets: 1);
      await writer.change(LoggedSets.table, 'squat.0.1', [
        LoggedSets.isWarmup(true),
      ]);
      await writer.add(
        Exercises.table,
        Exercise(
          id: 'own',
          ownName: 'Own',
          kind: ExerciseKind.reps,
          deletion: Deletion(today.utc),
        ),
      );
      await train(writer, 'own', const [(1, 0, 5)], kind: ExerciseKind.reps);
    });
    expect(await all(), isEmpty);
    final page = await one('squat');
    expect(page.values, isEmpty);
    expect(page.spans, isEmpty);
  });

  test('an answer that starts afresh counts for both pages', () async {
    await services.database.write((writer) async {
      await train(writer, 'romanian_deadlift', falling);
      await writer.add(
        ProgressAnswers.table,
        ProgressAnswer(
          id: 'a',
          exerciseId: 'romanian_deadlift',
          question: QuestionKind.whyWeaker.stored,
          answer: WeakerReason.onPurpose.stored,
          asked: today,
        ),
      );
    });
    expect((await one('romanian_deadlift')).trend.missing, Missing.workouts);
    expect((await all()).single.trend.state, TrendState.notEnough);
  });

  test('how much of the past: only what shows more', () async {
    await services.database.write((writer) async {
      await train(writer, 'squat', rising);
      await train(writer, 'bench_press', const [(500, 60, 8), (5, 80, 8)]);
      await train(writer, 'leg_curl', const [(800, 30, 15), (700, 30, 8)]);
    });
    expect((await one('squat')).spans, [ProgressSpan.months]);
    expect((await one('bench_press')).spans, [
      ProgressSpan.months,
      ProgressSpan.all,
    ]);
    expect((await one('leg_curl')).spans, [ProgressSpan.all]);
  });

  test('without a known direction no maximum is estimated', () async {
    await services.database.write(fillAll);
    expect((await one('own')).measureIn(ProgressSpan.months), Measure.weight);
    expect(
      (await one('leg_curl')).measureIn(ProgressSpan.months),
      Measure.estimatedMax,
    );
  });

  test('five years with a thousand workouts stay quick', () async {
    await services.database.write((writer) async {
      await train(writer, 'squat', [
        for (var i = 0; i < 260; i++)
          (1820 - 7 * i, 60 + i / 10 + i % 3, 6 + i % 4),
      ], sets: 3);
      // The same for 29 others, by copying: row by row would take long.
      final list = await services.exerciseList;
      final others = list.exercises.skip(1).take(29).map((it) => it.key);
      const changed = {
        'id': "?1 || '.' || id",
        'workout_id': "?1 || '.' || workout_id",
        'workout_exercise_id': "?1 || '.' || workout_exercise_id",
        'exercise_id': '?1',
      };
      for (final table in ['workout', 'workout_exercise', 'logged_set']) {
        final columns = [
          for (final row in await writer.sql('PRAGMA table_info($table)'))
            row.value(const Field<String>('name')),
        ];
        final values = [for (final it in columns) changed[it] ?? it];
        for (final key in others) {
          await writer.run(
            'INSERT INTO $table (${columns.join(', ')}) '
            "SELECT ${values.join(', ')} FROM $table WHERE id LIKE 'squat.%'",
            [key],
          );
        }
      }
    });
    Future<int> timed(Future<void> Function() action) async {
      await action();
      final watch = Stopwatch()..start();
      await action();
      return watch.elapsedMilliseconds;
    }

    expect(await all(), hasLength(30));
    final forAll = await timed(all);
    final forOne = await timed(() => one('squat'));
    printOnFailure('all $forAll ms, one $forOne ms');
    // ignore: avoid_print
    print('23,400 sets, 30 exercises: list $forAll ms, one page $forOne ms');
    // Far more than it takes, so that a busy machine doesn't fail it.
    expect(forAll, lessThan(1500));
    expect(forOne, lessThan(500));
  });
}
