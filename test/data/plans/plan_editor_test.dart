// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/new_id.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/plan_content.dart';
import 'package:jolokilo/domain/plans/starter_plans.dart';

import '../../support/services.dart';
import '../support.dart';
import '../../plans/editor/samples.dart';

void main() {
  late Directory folder;
  late AppServices services;
  late JolokiloDatabase database;
  late PlanEditor editor;
  late PlanStore store;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder);
    database = services.database;
    await database.write(fillEditorPlans);
    editor = PlanEditor(database);
    store = PlanStore(database);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<PlanContent> content(String plan) async =>
      (await editor.read(plan, await services.exerciseList))!;
  Future<List<String>> exercises(String plan) async => [
    for (final it in (await content(plan)).exercises) it.exercise.id,
  ];
  Future<PlanExercise> row(String id) async =>
      (await database.read.one(PlanExercises.table, id))!;
  Future<int?> grams(String id) async => (await row(id)).target.weightGrams;

  Future<List<PlanRow>> change(
    String id, {
    int? grams,
    int? reps,
    bool? inAll,
    List<PlanRow> startFrom = const [],
  }) async {
    final old = await row(id);
    return editor.changeExercise(
      PlanExercise(
        id: id,
        planId: old.planId,
        exerciseId: old.exerciseId,
        position: old.position,
        sets: old.sets,
        target: Effort(
          weightGrams: grams ?? old.target.weightGrams,
          reps: reps ?? old.target.reps,
        ),
        restSeconds: old.restSeconds,
        weightInAllPlans: inAll ?? old.weightInAllPlans,
      ),
      startFrom: startFrom,
    );
  }

  group('starter plans', () {
    for (final choice in StarterChoice.values) {
      test('${choice.name} trains every muscle with basic movements', () async {
        final list = await services.exerciseList;
        final made = await store.addStarterPlans(
          choice,
          folderName: 'New',
          nameOf: (plan) => plan.name,
        );
        expect(made.current, isTrue);
        final library = await store.read();
        expect(library.current!.name, 'New');
        final plans = library.plansIn(library.current!.id);
        expect(plans, hasLength(choice.plans.length));

        final trained = <TrainedMuscle>{};
        final others = <String>{};
        for (final line in plans) {
          final plan = await content(line.plan.id);
          for (final it in plan.exercises) {
            expect(it.planned.target.weightGrams, isNull);
            expect(it.exercise.kind, isNot(ExerciseKind.seconds));
            if (!it.exercise.isBasic) others.add(it.exercise.id);
          }
          // "Light" does not count.
          trained.addAll([
            for (final MapEntry(:key, :value) in plan.muscles.entries)
              if (value != MuscleRole.light) key,
          ]);
        }
        expect(
          trained,
          containsAll(TrainedMuscle.values.where((it) => it.isCounted)),
        );
        expect(others, hasLength(1));
        expect(
          list.byKey[others.single]!.muscles[TrainedMuscle.sideAbs],
          MuscleRole.main,
        );
      });
    }

    test('undo moves them to the bin and marks the old folder', () async {
      final made = await store.addStarterPlans(
        StarterChoice.pushPullLegs,
        folderName: 'My split',
        nameOf: (plan) => plan.name,
      );
      // The name was taken.
      expect(made.folder, 'My split 2');
      await made.undo();
      final library = await store.read();
      expect(library.folders.single.id, 'split');
      expect(library.current!.id, 'split');
      final binned = await database.read.all(Plans.table, bin: Bin.only);
      expect(binned, hasLength(3));
      expect(binned.first.deletion!.withId, isNotNull);
    });

    test('undo keeps the folder if another plan is in it', () async {
      final made = await store.addStarterPlans(
        StarterChoice.fullBody,
        folderName: 'New',
        nameOf: (plan) => plan.name,
      );
      await store.addPlan('Mine');
      await made.undo();
      final library = await store.read();
      final kept = library.folders.singleWhere((it) => it.name == 'New');
      expect(library.plansIn(kept.id).single.plan.name, 'Mine');
      expect(library.current!.id, 'split');
    });

    test('in a chosen folder the mark stays where it is', () async {
      final other = await store.addFolder('Holiday');
      final made = await store.addStarterPlans(
        StarterChoice.upperLower,
        folderId: other,
        folderName: 'New',
        nameOf: (plan) => plan.name,
      );
      expect((made.folder, made.current), ('Holiday', false));
      expect((await store.read()).current!.id, 'split');
      expect((await store.read()).plansIn(other), hasLength(2));
      await made.undo();
      expect((await store.read()).plansIn(other), isEmpty);
      expect((await store.read()).folder(other), isNotNull);
    });
  });

  test('empty plans get a free name and go into the current folder', () async {
    final first = await store.addPlan('My plan');
    final second = await store.addPlan('My plan');
    final library = await store.read();
    expect(library.plan(first)!.plan.name, 'My plan');
    expect(library.plan(second)!.plan.name, 'My plan 2');
    expect(library.plan(second)!.plan.folderId, 'split');
    expect((await content(first)).exercises, isEmpty);
  });

  test('the strongest role of a muscle counts for the plan', () async {
    final muscles = (await content('push')).muscles;
    expect(muscles[TrainedMuscle.chest], MuscleRole.main);
    // Helping in the bench press, main in the pushdown.
    expect(muscles[TrainedMuscle.triceps], MuscleRole.main);
    final kinds = await content('kinds');
    expect(kinds.muscles[TrainedMuscle.biceps], MuscleRole.helping);
    expect(kinds.muscles[TrainedMuscle.neck], MuscleRole.main);
    expect(kinds.muscles[TrainedMuscle.chest], isNull);
    // Not the user's own one, and not the basic movements, which were checked.
    expect(kinds.notChecked, 0);
    expect((await content('full')).notChecked, 0);
    // Nobody checked the leg raise. A variation is a guess, which is not counted.
    await editor.addExercise('full', 'leg_raise', id: newId());
    await editor.addExercise('full', 'lying_t_bar_row', id: newId());
    expect((await content('full')).notChecked, 1);
  });

  test('add, remove, undo and sort', () async {
    await editor.addExercise('kinds', 'dips', id: newId());
    await editor.addExercise('kinds', 'row', id: newId());
    expect(await exercises('kinds'), [
      'own',
      'pull_up',
      'plank',
      'dips',
      'row',
    ]);
    final added = (await content('kinds')).exercises.last.planned;
    expect((added.sets, added.target.reps, added.restSeconds), (3, 10, 120));
    expect(added.target.weightGrams, isNull);

    final before = await contents(database);
    final undo = await editor.removeExercise('kinds_pull_up');
    expect(await exercises('kinds'), ['own', 'plank', 'dips', 'row']);
    await undo();
    expect(await contents(database), before);
    await undo();
    expect(await contents(database), before);

    await editor.sortExercises('kinds', ['kinds_plank', 'kinds_own', 'gone']);
    // Those it does not name keep their order at the end.
    expect(await exercises('kinds'), [
      'plank',
      'own',
      'pull_up',
      'dips',
      'row',
    ]);
  });

  group('"Use this weight in all my plans"', () {
    test('is off at first; then other plans stay as they are', () async {
      expect((await row('push_bench_press')).weightInAllPlans, isFalse);
      await change('push_bench_press', grams: 90000);
      expect(await grams('push_bench_press'), 90000);
      expect(await grams('full_bench_press'), 70000);
      expect((await row('full_bench_press')).numbersChanged, isNull);
    });

    test('the time of new repetitions is kept, by the given clock', () async {
      final then = DateTime.utc(2031, 5, 6, 7);
      editor = PlanEditor(database, now: () => Moment(then, offsetMinutes: 60));
      final before = (await row('push_bench_press')).numbersChanged;
      await change('push_bench_press');
      expect((await row('push_bench_press')).numbersChanged, before);
      await change('push_bench_press', reps: 5);
      expect((await row('push_bench_press')).numbersChanged, then);
    });

    test('a new plan gets the time of the given clock', () async {
      final then = DateTime.utc(2031, 5, 6, 7);
      store = PlanStore(database, now: () => Moment(then, offsetMinutes: 60));
      final id = await store.addPlan('New');
      expect((await database.read.one(Plans.table, id))!.created, then);
    });

    test('names the other plans, but none in the archive', () async {
      final found = await editor.readExercise(
        'push_bench_press',
        await services.exerciseList,
      );
      expect(found!.otherPlans, ['Full body']);
    });

    test('a higher weight goes everywhere, a lower one nowhere', () async {
      await change('push_bench_press', inAll: true);
      // Switched on: this weight now.
      expect(await grams('full_bench_press'), 80000);
      expect((await row('full_bench_press')).weightInAllPlans, isTrue);
      expect((await row('full_bench_press')).target.reps, 10);
      expect((await row('full_bench_press')).numbersChanged, isNotNull);

      // It works from the other plan too.
      await change('full_bench_press', grams: 82500);
      expect(await grams('push_bench_press'), 82500);
      await change('full_bench_press', grams: 60000);
      expect(await grams('push_bench_press'), 82500);
      // Other numbers don't lift the lighter one.
      await change('push_bench_press', reps: 6);
      expect(await grams('full_bench_press'), 60000);
      // Higher than before, but not than the other.
      await change('full_bench_press', grams: 65000);
      expect(await grams('push_bench_press'), 82500);

      expect(await grams('old_bench_press'), 50000);
      expect((await row('old_bench_press')).weightInAllPlans, isTrue);
    });

    test('a new plan takes part', () async {
      await change('push_bench_press', inAll: true);
      await editor.addExercise('kinds', 'bench_press', id: 'new');
      expect(await grams('new'), 80000);
      expect((await row('new')).weightInAllPlans, isTrue);
    });

    test('a weight of somebody else is not given on, until the user takes it '
        'as his own', () async {
      // As a plan from a file is stored: nobody has changed the numbers here.
      await database.write(
        (it) => it.change(PlanExercises.table, 'full_bench_press', [
          PlanExercises.target(const Effort(weightGrams: 150000, reps: 5)),
        ]),
      );
      await change('push_bench_press', grams: 60000, inAll: true);
      final since = (await row('push_bench_press')).numbersChanged;
      expect(await grams('full_bench_press'), 150000);
      await editor.addExercise('kinds', 'bench_press', id: 'new');
      expect(await grams('new'), 60000);
      expect((await row('new')).numbersChanged, since);
      // Without the first place the new one still knows it.
      await editor.removeExercise('push_bench_press');
      await editor.addExercise('empty', 'bench_press', id: 'newer');
      expect(await grams('newer'), 60000);

      // Turned off, and on again right at the heavy one.
      await change('new', inAll: false);
      final before = await contents(database);
      final rows = await change('full_bench_press', inAll: true);
      expect(await grams('new'), 150000);
      await editor.addExercise('push', 'bench_press', id: 'newest');
      expect(await grams('newest'), 150000);
      await editor.removeExercise('newest');
      await editor.putBack(rows);
      expect(await contents(database), before);
    });

    test('the lighter one of two in a plan stays light', () async {
      await editor.addExercise('full', 'bench_press', id: 'light');
      await change('light', grams: 40000);
      await change('push_bench_press', grams: 85000, inAll: true);
      expect(await grams('full_bench_press'), 85000);
      expect(await grams('light'), 40000);
    });

    Future<Set<bool>> switches() async => {
      for (final it in await database.read.all(PlanExercises.table))
        if (it.exerciseId == 'bench_press') it.weightInAllPlans,
    };

    test('holds for both rows of a plan that has the exercise twice', () async {
      await editor.addExercise('push', 'bench_press', id: 'light');
      await change('light', grams: 40000);
      await change('full_bench_press', inAll: true);
      expect(await switches(), {true});
      await change('push_bench_press', inAll: false);
      expect(await switches(), {false});

      await change('light', grams: 95000);
      expect(await grams('full_bench_press'), 70000);
      await editor.addExercise('kinds', 'bench_press', id: 'later');
      expect(await grams('later'), isNull);
      expect(await switches(), {false});

      await change('light', inAll: true);
      expect(await switches(), {true});
    });

    test('holds in the archive and in the bin, whose weights stay', () async {
      await change('push_bench_press', inAll: true);
      await store.archivePlan('full');
      final undoBin = await store.binPlan('old');
      await change('push_bench_press', inAll: false);
      expect(await switches(), {false});
      await store.bringBack('full');
      await undoBin();
      await change('full_bench_press', grams: 99000);
      await change('old_bench_press', grams: 99000);
      expect(await grams('push_bench_press'), 80000);

      await store.archivePlan('full');
      await store.binPlan('old');
      await change('push_bench_press', grams: 120000, inAll: true);
      expect(await switches(), {true});
      expect(await grams('full_bench_press'), 99000);
      expect(await grams('old_bench_press'), 99000);
    });

    test('is known from the archive by a plan that comes later', () async {
      await change('push_bench_press', inAll: true);
      await store.archivePlan('push');
      await store.archivePlan('full');
      await editor.addExercise('kinds', 'bench_press', id: 'later');
      expect(await grams('later'), isNull);
      expect(await switches(), {true});
    });

    test('a removed row comes back with the switch as it is now', () async {
      await change('push_bench_press', inAll: true);
      final undo = await editor.removeExercise('full_bench_press');
      await change('push_bench_press', inAll: false);
      await undo();
      expect(await switches(), {false});
    });

    test('undo, and a number that was stored on the way', () async {
      final before = await contents(database);
      final rows = await change('push_bench_press', grams: 800000, inAll: true);
      expect(await grams('full_bench_press'), 800000);
      final all = await change(
        'push_bench_press',
        grams: 85000,
        inAll: true,
        startFrom: rows,
      );
      expect(await grams('full_bench_press'), 85000);
      await editor.putBack(all);
      expect(await contents(database), before);
    });
  });

  test('workouts never change with the plan', () async {
    final service = WorkoutService(database);
    Future<String> workouts() async {
      final all = await contents(database);
      return all.substring(all.indexOf('\nworkout\n'));
    }

    final outcome = await service.start('push', nameOf: (it) => it.id);
    expect(outcome, isA<WorkoutStarted>());
    final before = await workouts();
    await change('push_bench_press', grams: 90000, inAll: true);
    await editor.removeExercise('push_side_raise');
    await editor.addExercise('push', 'dips', id: newId());
    await editor.sortExercises('push', ['push_triceps_pushdown']);
    expect(await workouts(), before);
  });
}
