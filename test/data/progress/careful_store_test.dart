// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/progress/careful_store.dart';
import 'package:jolokilo/data/progress/progress_queries.dart';
import 'package:jolokilo/data/progress/test_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/progress/careful.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/questions.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import '../../features/progress/samples.dart';
import '../../features/progress/try_samples.dart';
import '../../support/services.dart';

const _rdl = 'romanian_deadlift';
const _bench = 'bench_press';

void main() {
  late Directory folder;
  late AppServices services;
  late JolokiloDatabase database;
  late CarefulStore store;
  late TestStore tests;
  var now = today;

  setUp(() async {
    now = today;
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder, now: () => now);
    database = services.database;
    store = CarefulStore(database, now: () => now);
    tests = TestStore(database, now: () => now);
    await database.write((it) async {
      await it.add(
        Folders.table,
        const Folder(id: 'split', name: 'Split', position: 0),
      );
      await train(it, _rdl, falling);
      await train(it, _bench, flat);
      await addPlan(it, 'Push');
      await addPlan(it, 'Pull', exercise: _rdl);
    });
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  void goTo(int daysLater) => now = daysBefore(-daysLater);
  Future<CarefulView> read([String? id]) async =>
      store.read(await services.exerciseList, exerciseId: id);
  Future<ExerciseToTry> page(String id) async =>
      (await tests.read(id, await services.exerciseList))!;
  Future<QuestionKind?> asked() async => (await tests.questionAfter(
    '$_rdl.13',
    await services.exerciseList,
  ))?.kind;
  Future<List<String?>> answers() async => [
    for (final it in await database.read.all(
      ProgressAnswers.table,
      orderBy: 'asked_utc_ms',
    ))
      it.answer,
  ];
  Future<void> fine(BodyRegion it) async =>
      store.fineAgain(it, await services.exerciseList);

  test('nothing is stored before the user says something', () async {
    expect((await read(_rdl)).regions, isEmpty);
    expect(await answers(), isEmpty);
    expect(await asked(), QuestionKind.whyWeaker);
  });

  test('the part that hurts, for what uses it and nothing else', () async {
    await store.careFor(BodyRegion.lowerBack, exerciseId: _rdl);
    await store.careFor(BodyRegion.lowerBack, exerciseId: _rdl);
    expect(await database.read.all(CarefulWiths.table), hasLength(1));
    expect(await answers(), ['pain']);
    final view = await read(_rdl);
    expect(view.regions, [BodyRegion.lowerBack]);
    expect(view.exercises.map((it) => it.id), [_rdl]);
    expect(view.places.map((it) => it.planName), ['Pull']);
    expect((await page(_rdl)).hurts, isTrue);
    expect(await asked(), isNull);
    // The bench press does not use the lower back.
    expect((await page(_bench)).suggestions, isNotEmpty);
    // Also not after six weeks: the app knows why.
    goTo(43);
    await database.write((it) => train(it, _rdl, falling, prefix: 'more '));
    expect(await asked(), isNull);
  });

  test('pain where the app would not expect it counts, too', () async {
    await store.careFor(BodyRegion.knee, exerciseId: _bench);
    final view = await read(_bench);
    expect(view.exercises.map((it) => it.id), containsAll([_bench, _rdl]));
    expect(view.exercises.first.id, _bench);
    expect((await page(_bench)).suggestions, isEmpty);
  });

  test('fine again on another day: the trend starts afresh', () async {
    await store.careFor(BodyRegion.lowerBack, exerciseId: _rdl);
    goTo(10);
    await fine(BodyRegion.lowerBack);
    expect((await read()).regions, isEmpty);
    expect(await answers(), ['pain', painOver]);
    final row = (await database.read.all(CarefulWiths.table)).single;
    expect(row.untilDay, daysBefore(-9).day);
    expect((await page(_rdl)).hurts, isFalse);
    expect((await page(_rdl)).progress.trend.state, TrendState.notEnough);
    expect(await asked(), isNull);
  });

  test('a wrong tap is taken back without a trace', () async {
    await store.careFor(BodyRegion.hip, exerciseId: _rdl);
    await fine(BodyRegion.hip);
    expect(await answers(), isEmpty);
    expect(await database.read.all(CarefulWiths.table), isEmpty);
    expect(await asked(), QuestionKind.whyWeaker);
  });

  test('of two parts one is fine again', () async {
    await store.careFor(BodyRegion.lowerBack, exerciseId: _rdl);
    await store.careFor(BodyRegion.elbow, exerciseId: _bench);
    goTo(5);
    await fine(BodyRegion.elbow);
    expect((await page(_bench)).hurts, isFalse);
    expect((await page(_rdl)).hurts, isTrue);
    await fine(BodyRegion.lowerBack);
    expect((await page(_rdl)).hurts, isFalse);
  });

  test('with the last part all pain is over', () async {
    await store.careFor(BodyRegion.knee, exerciseId: _bench);
    await store.careFor(BodyRegion.hip, exerciseId: _rdl);
    goTo(5);
    await fine(BodyRegion.knee);
    // Pain in the bench press fits to neither, so the app stays careful.
    expect((await page(_bench)).hurts, isTrue);
    await fine(BodyRegion.hip);
    expect((await page(_bench)).hurts, isFalse);
  });

  test('the other answers, and "Undo"', () async {
    for (final it in WeakerReason.values) {
      if (it == WeakerReason.pain) continue;
      final undo = await store.answer(_rdl, it);
      expect(await asked(), isNull, reason: '$it');
      expect(
        (await page(_rdl)).progress.trend.state,
        it.startsAfresh ? TrendState.notEnough : TrendState.falling,
      );
      await undo();
      expect(await asked(), QuestionKind.whyWeaker);
    }
  });

  test('another exercise takes the place, and "Undo" brings it back', () async {
    final editor = PlanEditor(database, now: () => now);
    final own = SetGoals.each(const [
      Effort(weightGrams: 60000, reps: 12),
      Effort(weightGrams: 80000, reps: 8),
    ]);
    await database.write((it) async {
      await it.setGoals('Pull $_rdl', own);
      await addTest(it, daysAgo: 9, exercise: _rdl, place: 'Pull $_rdl');
    });
    Future<List<PlanExercise>> pull() => database.read.all(
      PlanExercises.table,
      where: [PlanExercises.planId('Pull')],
    );
    final undo = await editor.swapExercise(['Pull $_rdl', 'gone'], 'leg_curl');
    final it = (await pull()).single;
    expect(it.exerciseId, 'leg_curl');
    expect((it.sets, it.target.reps, it.restSeconds), (2, 8, 120));
    // Never the weight of the other exercise.
    expect(it.target.weightGrams, isNull);
    await undo!();
    final back = (await pull()).single;
    expect((back.id, back.exerciseId), ('Pull $_rdl', _rdl));
    final goals = (await database.readTogether(
      (reader) => reader.withGoals(back),
    )).goals;
    expect(goals.isSameAs(own), isTrue);
    expect(
      (await database.read.all(ProgressTests.table)).single.planExerciseId,
      'Pull $_rdl',
    );
    expect(await editor.swapExercise(['gone'], 'leg_curl'), isNull);
    // Seconds instead of repetitions.
    await editor.swapExercise(['Pull $_rdl'], 'plank');
    expect((await pull()).single.target.seconds, 30);
  });

  test('the answers and the parts are in the file with all data', () async {
    await store.careFor(BodyRegion.lowerBack, exerciseId: _rdl);
    await store.answer(_bench, WeakerReason.onPurpose);
    final file = File('${folder.path}/export.json');
    await writeExport(
      database,
      file: file,
      exercises: await services.exerciseList,
      language: 'en',
      now: now.utc,
    );
    final export = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    expect(
      (export['careful_with']! as List).single,
      allOf(
        containsPair('region', 'lower_back'),
        containsPair('since_day', now.day),
        containsPair('until_day', null),
      ),
    );
    expect([
      for (final it in export['progress_answers']! as List)
        ((it as Map)['exercise_id'], it['answer']),
    ], unorderedEquals([(_rdl, 'pain'), (_bench, 'on_purpose')]));
  });

  test('the order in which exercises were really done', () async {
    await database.write((it) async {
      // Planned first, done last.
      await train(it, 'squat', const [(3, 100, 5)], position: 5);
      await it.change(WorkoutExercises.table, 'squat.0', [
        WorkoutExercises.workoutId('$_bench.15'),
      ]);
      await it.run(
        'UPDATE logged_set SET logged_utc_ms = logged_utc_ms + 600000 '
        "WHERE workout_exercise_id = '$_bench.15'",
        const [],
      );
    });
    final list = await services.exerciseList;
    List<int?> places(Iterable<WorkoutValue> some) => [
      for (final it in some) it.place,
    ];
    final bench = (await database.progressOf(_bench, list, now: now))!;
    expect(places(bench.values), [...List.filled(15, 0), 1]);
    for (final it in await database.progressOfAll(list, now: now)) {
      final page = (await database.progressOf(it.exercise.id, list, now: now))!;
      expect(places(it.trend.from), places(page.trend.from));
    }
  });
}
