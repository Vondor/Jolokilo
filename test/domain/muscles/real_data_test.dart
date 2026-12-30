// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/muscle_balance.dart';
import 'package:jolokilo/domain/muscles/planned_sets.dart';
import 'package:jolokilo/domain/muscles/set_count.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';
import 'package:jolokilo/domain/plans/plan_content.dart';
import 'package:jolokilo/domain/plans/starter_plans.dart';

import '../../support/services.dart';
import '../../workouts/support.dart' show Clock, Short, kilos;
import 'samples.dart' show noon;

/// The rules with what the other parts of the app really store: the exercise
/// list, the starter plans and a workout.
void main() {
  late AppServices services;
  late Folder folder;
  late List<PlanContent> plans;

  setUp(() async {
    final directory = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(directory);
    addTearDown(() async {
      await services.database.close();
      directory.deleteSync(recursive: true);
    });
  });

  Future<void> add(StarterChoice choice) async {
    final store = PlanStore(services.database);
    await store.addStarterPlans(
      choice,
      folderName: 'Split',
      nameOf: (plan) => plan.name,
    );
    final library = await store.read();
    folder = library.current!;
    final editor = PlanEditor(services.database);
    plans = [
      for (final it in library.plansIn(folder.id))
        (await editor.read(it.plan.id, await services.exerciseList))!,
    ];
  }

  Iterable<num> counts(MuscleBalance balance) =>
      balance.muscles.values.map((it) => it.perWeek.hundredths / 100);

  test('the starter plans give what docs/RESEARCH.md says', () async {
    for (final (choice, least, most) in [
      (StarterChoice.fullBody, 1, 3.5),
      (StarterChoice.upperLower, 1.5, 7.5),
      (StarterChoice.pushPullLegs, 1.5, 10.5),
    ]) {
      await add(choice);
      final all = counts(plannedBalance(folder, plans)).toList()..sort();
      expect((all.first, all.last), (least, most), reason: choice.name);
    }
  });

  test('a stored workout, with a warm-up and a removed set', () async {
    await add(StarterChoice.pushPullLegs);
    final clock = Clock(noon('2026-12-24'));
    final service = WorkoutService(services.database, now: clock.call);
    final running = await service.begin(plans.first.plan.id);
    final bench = running.exercises.first.exercise;
    expect(bench.exerciseId, 'bench_press');
    await service.next(0, kilos(40, 10));
    await service.next(0, kilos(80, 8));
    await service.next(0, kilos(80, 8));
    final removed = await service.next(0, kilos(80, 7));
    await service.removeSet(removed.id);
    await service.finish(running.workout.id);

    final view = (await service.workout(running.workout.id))!;
    final list = await services.exerciseList;
    final trained = TrainedWorkout(view.workout, [
      for (final it in view.exercises)
        TrainedExercise(
          it.exercise,
          muscles: it.muscles,
          sets: [for (final set in it.sets) set.set],
          known: await services.database.knownExercise(
            it.exercise.exerciseId!,
            list,
          ),
        ),
    ]);
    final balance = trainedBalance(
      [trained],
      period: TrainedPeriod.sevenDays,
      now: noon('2026-12-29'),
    );
    final chest = balance.muscles[TrainedMuscle.chest]!;
    expect(chest.perWeek, const SetCount.halves(4));
    expect(chest.from.single.sets, 2);
    // Its muscles are not checked yet, and the copy is the list's.
    final now = trained.exercises.first.known!;
    expect(
      balance.notChecked.map((it) => it.exerciseId),
      now.checkState == CheckState.notChecked ? ['bench_press'] : isEmpty,
    );
  });
}
