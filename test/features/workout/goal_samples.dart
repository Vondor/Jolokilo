// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/platform/rest/rest_signal.dart';

import 'samples.dart';

/// A made-up plan with a pyramid (40, 50, 60 kg), its other way round, one in
/// repetitions alone and an exercise with the same in every set.
final pyramid = {
  'bench_press': [kilos(40, 12), kilos(50, 10), kilos(60, 8)],
  'squat': [kilos(102.5, 6), kilos(92.5, 8), kilos(82.5, 10), kilos(72.5, 12)],
  'dips': const [Effort(reps: 12), Effort(reps: 10), Effort(reps: 8)],
  'side_raise': [kilos(10, 12), kilos(10, 12)],
};

/// The sample database with the plan `pyramid`. If [past], it was done once,
/// on 24 Dec, with a bit more than the goal in the second set.
Future<(AppServices, Clock)> openPyramid(
  WidgetTester tester, {
  bool past = true,
  RestSignal? restSignal,
}) async {
  final (services, clock) = await openWorkouts(
    tester,
    past: false,
    restSignal: restSignal,
  );
  await services.database.write((writer) async {
    await writer.add(
      Plans.table,
      Plan(
        id: 'pyramid',
        folderId: null,
        name: 'Pyramid',
        position: 9,
        created: DateTime.utc(2026, 10),
      ),
    );
    for (final (place, MapEntry(key: exercise, value: goals))
        in pyramid.entries.indexed) {
      await writer.add(
        PlanExercises.table,
        PlanExercise(
          id: 'pyramid $exercise',
          planId: 'pyramid',
          exerciseId: exercise,
          position: place,
          sets: 1,
          target: goals.first,
          restSeconds: 120,
        ),
      );
      await writer.setGoals('pyramid $exercise', SetGoals.each(goals));
    }
  });
  if (past) {
    clock.forward(days: -5);
    await startPlan(services, 'pyramid');
    for (final (index, goals) in pyramid.values.indexed) {
      for (final (set, goal) in goals.indexed) {
        await services.workouts.next(
          index,
          index == 0 && set == 1 ? kilos(52.5, 10) : goal,
        );
      }
    }
    clock.forward(minutes: 40);
    await finishRunning(services);
    clock.now = clockOfToday().now;
  }
  return (services, clock);
}
