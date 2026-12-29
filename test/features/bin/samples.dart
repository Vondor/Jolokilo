// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/cardio/cardio_store.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../exercises/samples.dart' show addOwn, ownId;
import '../home/samples.dart';

export '../home/samples.dart';

/// Somebody who opens the app once a day.
Future<void> waitDays(AppServices services, Clock clock, int days) async {
  final bin = BinStore(services.database, now: clock.call);
  await bin.look();
  for (var day = 0; day < days; day++) {
    clock.forward(days: 1);
    await bin.look();
  }
}

/// The split and its workouts with one thing of every kind in the bin, and
/// three removed sets of one workout. Monday, 18 January.
Future<(AppServices, Clock)> openBin(WidgetTester tester) async {
  final (services, clock) = await openSplit(tester);
  final plans = PlanStore(services.database, now: clock.call);
  final workouts = services.workouts;
  await services.database.write((writer) async {
    await addOwn(writer);
    await writer.add(
      Folders.table,
      const Folder(id: 'winter', name: 'Winter', position: 1),
    );
    for (final (index, name) in ['Upper body', 'Lower body', 'Arms'].indexed) {
      await writer.add(
        Plans.table,
        Plan(
          id: 'w$index',
          folderId: 'winter',
          name: name,
          position: index,
          created: DateTime.utc(2026, 10, 5),
        ),
      );
    }
  });
  Future<String> workout(String plan) async => (await workouts.past())
      .firstWhere((it) => it.workout.planId == plan)
      .workout
      .id;
  Future<void> removeSets(String plan, List<(int, int)> sets) async {
    final view = (await workouts.workout(await workout(plan)))!;
    for (final (exercise, set) in sets) {
      await workouts.removeSet(view.exercises[exercise].sets[set].set.id);
      // The newest is on top.
      clock.forward(seconds: 5);
    }
  }

  await services.database.binOwnExercise(ownId, now: clock.now.utc);
  await waitDays(services, clock, 6);
  await workouts.remove(await workout('push'));
  await waitDays(services, clock, 4);
  await plans.binPlan('w2');
  await waitDays(services, clock, 2);
  await plans.binFolder('winter');
  await waitDays(services, clock, 3);
  await removeSets('legs', [(0, 3)]);
  await waitDays(services, clock, 4);
  await removeSets('pull', [(0, 1), (0, 2), (3, 0)]);
  await waitDays(services, clock, 1);
  final run = (await services.database.read.all(CardioEntries.table)).single;
  await CardioStore(services.database, now: clock.call).remove(run.id);
  await waitDays(services, clock, 0);
  return (services, clock);
}
