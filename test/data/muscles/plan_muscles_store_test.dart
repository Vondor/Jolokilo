// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/muscles/plan_muscles_store.dart';
import 'package:jolokilo/data/muscles/trained_workouts.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/plan_muscles.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';

import '../../features/muscles/sample_split.dart';
import '../../features/muscles/sample_training.dart';
import '../../support/services.dart';

void main() {
  late Directory folder;
  late AppServices services;
  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder, now: () => tuesday);
    await services.database.write((it) => fillSplit(it, plans: trainedPlans));
  });
  tearDown(() async {
    await services.database.close();
    folder.deleteSync(recursive: true);
  });

  Future<PlanMuscles?> read() =>
      services.database.musclesOfPlan('push', now: tuesday);

  Future<List<num>> chest() async => [
    for (final it in (await read())!.workouts)
      it.setsOf(TrainedMuscle.chest).hundredths / 100,
  ];

  test('years ago and today, what was really done, the oldest first', () async {
    await services.database.write((it) async {
      await logWorkout(it, daysBefore(2), {'legs_all': 3}, plan: 'push');
      await logWorkout(it, daysBefore(1100), {'bench_press': 3}, plan: 'push');
      await logWorkout(it, daysBefore(9), push, plan: 'push', warmups: 2);
      // Another plan, none, the bin, the future, and one that still runs.
      await logWorkout(it, daysBefore(3), push, plan: 'pull');
      await logWorkout(it, daysBefore(4), push);
      await logWorkout(
        it,
        daysBefore(5),
        push,
        plan: 'push',
        deletion: Deletion(tuesday.utc), //
      );
      await logWorkout(it, daysBefore(-5), push, plan: 'push');
      await logWorkout(it, daysBefore(0), push, plan: 'push', isRunning: true);
    });
    expect(await chest(), [3, 7, 0]);
    final all = (await read())!;
    expect(all.workouts.first.started.day, daysBefore(1100).day);
    expect(PlanMuscles.musclesOf(all.workouts).first, TrainedMuscle.chest);
  });

  test('the same number as "Really trained"', () async {
    await services.database.write(
      (it) => logWorkout(it, daysBefore(1), push, plan: 'push'),
    );
    final balance = trainedBalance(
      await services.database.trainedWorkouts(
        await services.exerciseList,
        now: tuesday,
      ),
      period: TrainedPeriod.sevenDays,
      now: tuesday,
    );
    final workout = (await read())!.workouts.single;
    for (final it in balance.muscles.values) {
      expect(workout.setsOf(it.muscle), it.perWeek, reason: it.muscle.name);
    }
  });

  test('a workout without counted muscles is a workout with none', () async {
    await services.database.write((it) async {
      await fillOthers(it);
      await logWorkout(it, daysBefore(2), {'others': 3}, plan: 'push');
    });
    expect(await chest(), [0]);
    expect(PlanMuscles.musclesOf((await read())!.workouts), isEmpty);
  });

  test('a changed, archived, binned and erased plan', () async {
    final store = PlanStore(services.database, now: () => tuesday);
    await services.database.write((it) async {
      await logWorkout(it, daysBefore(9), push, plan: 'push');
      await it.run("DELETE FROM plan_exercise WHERE plan_id = 'push'", []);
    });
    expect(await chest(), [7]);
    await store.archivePlan('push');
    expect(await chest(), [7]);
    await store.binPlan('push');
    expect(await chest(), [7]);
    final bin = BinStore(services.database, now: () => tuesday);
    await bin.empty(await bin.read());
    expect(await read(), isNull);
  });
}
