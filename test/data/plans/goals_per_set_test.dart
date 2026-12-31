// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/home/home_queries.dart';
import 'package:jolokilo/data/muscles/current_split.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';

import '../../plans/editor/samples.dart';
import '../../support/services.dart';
import '../support.dart';

/// Plan "push" has the bench press with 80 kg, "full" with 70 kg, both three
/// times, and "old" in the archive with 50 kg.
const _push = 'push_bench_press';
const _full = 'full_bench_press';

Effort _kilos(num kilos, int reps) =>
    Effort(weightGrams: (kilos * 1000).round(), reps: reps);

final _pyramid = SetGoals.each([
  _kilos(60, 12),
  _kilos(75, 10),
  _kilos(90, 6),
  _kilos(75, 10),
]);

void main() {
  late Directory folder;
  late AppServices services;
  late JolokiloDatabase database;
  late PlanEditor editor;
  late PlanStore store;
  final now = DateTime.utc(2031, 5, 6, 7);

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder);
    database = services.database;
    await database.write(fillEditorPlans);
    Moment clock() => Moment(now, offsetMinutes: 60);
    editor = PlanEditor(database, now: clock);
    store = PlanStore(database, now: clock);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<PlanRow> read(String id) async => database.read.withGoals(
    (await database.read.one(PlanExercises.table, id))!,
  );
  String show(SetGoals it) => [
    for (var place = 1; place <= it.sets; place++)
      '${(it.of(place).weightGrams ?? 0) / 1000}x${it.of(place).reps}',
  ].join(' ');
  Future<String> goals(String id) async => show((await read(id)).goals);
  const pyramid = '60.0x12 75.0x10 90.0x6 75.0x10';

  /// Without [goals] as a page does it that knows only one number.
  Future<List<PlanRow>> change(
    String id, {
    SetGoals? goals,
    int? sets,
    Effort? target,
    bool? inAll,
    List<PlanRow> startFrom = const [],
  }) async {
    final old = (await read(id)).row;
    return editor.changeExercise(
      PlanExercise(
        id: id,
        planId: old.planId,
        exerciseId: old.exerciseId,
        position: old.position,
        sets: sets ?? old.sets,
        target: target ?? old.target,
        restSeconds: old.restSeconds,
        weightInAllPlans: inAll ?? old.weightInAllPlans,
      ),
      goals: goals,
      startFrom: startFrom,
    );
  }

  Future<int> rows() async =>
      (await database.read.all(SetGoalRows.ofPlans)).length;

  test('nobody who does the same in every set gets a row', () async {
    await change(_push, target: _kilos(85, 6), sets: 5);
    await change(_push, goals: SetGoals.each([_kilos(85, 5), _kilos(85, 5)]));
    expect(await rows(), 0);
    expect(await goals(_push), '85.0x5 85.0x5');
  });

  test('goals are stored for each set, with the heaviest one for all that '
      'asks for one number, and undone', () async {
    final before = await contents(database);
    final undo = await change(_push, goals: _pyramid);
    expect(await goals(_push), pyramid);
    final (:row, goals: _) = await read(_push);
    expect((row.sets, row.target.weightGrams, row.target.reps), (4, 90000, 6));
    expect(row.numbersChanged, now);
    final list = await services.exerciseList;
    final found = await editor.readExercise(_push, list);
    expect(show(found!.it.goals), pyramid);
    final content = (await editor.read('push', list))!;
    expect(
      [
        for (final it in content.exercises)
          if (it.goals.differ) (it.planned.id, show(it.goals)),
      ],
      [(_push, pyramid)],
    );
    expect(content.exercises.length, greaterThan(1));

    final with4 = await contents(database);
    final again = await change(_push, goals: SetGoals.same(3, _kilos(80, 8)));
    expect(await rows(), 0);
    await editor.putBack(again);
    expect(await contents(database), with4);
    await editor.putBack(undo);
    expect(await contents(database), before);
  });

  test('another number of sets keeps the goals; back on the same page brings '
      'the lost one back', () async {
    await change(_push, goals: _pyramid);
    await database.write(
      (it) => it.change(PlanExercises.table, _push, [
        PlanExercises.numbersChanged(null),
      ]),
    );
    await change(_push, sets: 5);
    expect(await goals(_push), '$pyramid 75.0x10');
    final before = await change(_push, sets: 2);
    expect(await goals(_push), '60.0x12 75.0x10');
    expect((await read(_push)).row.target.weightGrams, 75000);
    await change(_push, sets: 5, target: _kilos(90, 6), startFrom: before);
    expect(await goals(_push), '$pyramid 75.0x10');
    // Only the number of sets was changed.
    expect((await read(_push)).row.numbersChanged, isNull);
  });

  test('the time of the change also counts for a lighter set', () async {
    await change(_push, goals: _pyramid);
    await database.write(
      (it) => it.change(PlanExercises.table, _push, [
        PlanExercises.numbersChanged(null),
      ]),
    );
    await change(_push, goals: _pyramid);
    expect((await read(_push)).row.numbersChanged, isNull);
    await change(
      _push,
      goals: SetGoals.each([
        _kilos(62.5, 12),
        for (var place = 2; place <= 4; place++) _pyramid.of(place),
      ]),
    );
    expect((await read(_push)).row.target.weightGrams, 90000);
    expect((await read(_push)).row.numbersChanged, now);
  });

  test('a page that knows one number changes only the heaviest sets', () async {
    await change(_push, goals: _pyramid);
    await change(_push, target: _kilos(92.5, 6));
    expect(await goals(_push), '60.0x12 75.0x10 92.5x6 75.0x10');
  });

  group('"Use this weight in all my plans"', () {
    test('a pyramid gives nothing', () async {
      await change(_full, target: _kilos(72.5, 10));
      await change(_full, target: _kilos(70, 10));
      await change(_push, goals: _pyramid, inAll: true);
      expect(await goals(_full), startsWith('70.0x10 '));
      await editor.addExercise('kinds', 'bench_press', id: 'new');
      expect((await read('new')).row.target.weightGrams, 70000);
      expect((await read('new')).row.weightInAllPlans, isTrue);
      // The same everywhere again, although no set is heavier than before.
      final undo = await change(_push, goals: SetGoals.same(3, _kilos(90, 6)));
      expect(await goals(_full), startsWith('90.0x10 '));
      await editor.putBack(undo);
      expect(await goals(_full), startsWith('70.0x10 '));
      expect(await goals(_push), pyramid);
    });

    test(
      'a lighter place beside a pyramid is not the weight of a new plan',
      () async {
        await change(_push, goals: _pyramid, inAll: true);
        await editor.addExercise('push', 'bench_press', id: 'light');
        await change('light', target: _kilos(40, 15));
        await change(_full, goals: _pyramid);
        await editor.addExercise('kinds', 'bench_press', id: 'new');
        expect((await read('new')).row.target.weightGrams, isNull);
        expect((await read('new')).row.weightInAllPlans, isTrue);
        // One plan with a single weight is enough.
        await change(_full, goals: SetGoals.same(3, _kilos(70, 10)));
        await editor.addExercise('empty', 'bench_press', id: 'newer');
        expect((await read('newer')).row.target.weightGrams, 70000);
        expect(await goals('light'), startsWith('40.0x15 '));
      },
    );

    test('a pyramid gets nothing, also not a lighter one beside it', () async {
      await change(_full, goals: _pyramid);
      await editor.addExercise('full', 'bench_press', id: 'light');
      await change('light', target: _kilos(40, 15));
      await change(_push, target: _kilos(120, 3), inAll: true);
      expect(await goals(_full), pyramid);
      expect(await goals('light'), startsWith('40.0x15 '));
      expect((await read(_full)).row.weightInAllPlans, isTrue);
    });
  });

  test('a copied plan has its own goals', () async {
    await change(_push, goals: _pyramid);
    await store.copyPlan('push', nameOf: (name, number) => '$name $number');
    final copy =
        (await database.read.sql(
              "SELECT id FROM plan_exercise WHERE exercise_id = 'bench_press' "
              "AND plan_id IN (SELECT id FROM plan WHERE name = 'Push 1')",
            )).single.columns['id']!
            as String;
    expect(await goals(copy), pyramid);
    await change(copy, goals: SetGoals.same(3, _kilos(50, 8)));
    expect(await goals(_push), pyramid);
  });

  test('removed and brought back, in the bin, in the archive', () async {
    await change(_push, goals: _pyramid);
    final before = await contents(database);
    final undoRemove = await editor.removeExercise(_push);
    expect(await rows(), 0);
    await undoRemove();
    expect(await contents(database), before);
    await (await store.binPlan('push'))();
    expect(await contents(database), before);
    await store.archivePlan('push');
    await store.bringBack('push');
    expect(await contents(database), before);

    await store.binPlan('push');
    final bin = BinStore(database, now: () => Moment(now, offsetMinutes: 60));
    await bin.empty(await bin.read());
    expect(await rows(), 0);
  });

  test('the time on the first page counts every set as it is', () async {
    for (final id in ['incline_press', 'overhead_press', 'side_raise']) {
      await editor.removeExercise('push_$id');
    }
    await editor.removeExercise('push_triceps_pushdown');
    // The heaviest set is once a short one and once the longest.
    await change(
      _push,
      goals: SetGoals.each([
        _kilos(20, 150),
        for (var i = 0; i < 3; i++) _kilos(80, 1),
      ]),
    );
    // 2 min + 612 s + 6 min
    expect((await readHome(database)).minutes, 20);
    await change(
      _push,
      goals: SetGoals.each([
        _kilos(80, 150),
        for (var i = 0; i < 3; i++) _kilos(20, 1),
      ]),
    );
    expect((await readHome(database)).minutes, 20);
  });

  test('the current folder knows them, too', () async {
    await change(_push, goals: _pyramid);
    final split = await database.currentSplit(await services.exerciseList);
    final all = [for (final plan in split.plans) ...plan.exercises];
    expect(
      [
        for (final it in all)
          if (it.goals.differ) (it.planned.id, show(it.goals)),
      ],
      [(_push, pyramid)],
    );
  });

  test('a workout copies them and stays as it was', () async {
    final service = WorkoutService(database);
    Future<ExerciseView> bench() async => (await service.running())!.exercises
        .firstWhere((it) => it.exercise.exerciseId == 'bench_press');

    await change(_push, goals: _pyramid);
    await service.start('push', nameOf: (it) => it.id);
    final view = await bench();
    expect(show(view.goals!), pyramid);
    expect(view.setsPlanned, 4);
    // Whoever does not know them yet offers the heaviest.
    expect(view.exercise.planned!.target.weightGrams, 90000);

    await service.log(
      view.exercise.id,
      place: view.next.place,
      entry: SetEntry(_kilos(60, 12)),
    );
    await change(_push, goals: SetGoals.same(1, _kilos(100, 1)));
    await editor.removeExercise(_push);
    expect(show((await bench()).goals!), pyramid);
    final workout = (await service.running())!.workout.id;
    await service.finish(workout);
    final past = (await service.workout(workout))!.exercises
        .firstWhere((it) => it.exercise.exerciseId == 'bench_press');
    expect(show(past.goals!), pyramid);

    // An exercise with the same in every set has no rows here either, and one
    // added on the way has no goals.
    await service.start('full', nameOf: (it) => it.id);
    expect(show((await bench()).goals!), startsWith('70.0x10 70.0x10'));
    final running = (await service.running())!.workout.id;
    await service.addExercise(running, 'dips', nameOf: (it) => it.id);
    expect((await service.running())!.exercises.last.goals, isNull);
    expect(
      {
        for (final it in await database.read.all(SetGoalRows.ofWorkouts))
          it.ownerId,
      },
      {view.exercise.id},
    );
  });
}
