// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';
import 'package:jolokilo/features/workout/rest/rest_page.dart';
import 'package:jolokilo/platform/rest/rest_signal.dart';

import '../../support/services.dart';
import '../../workouts/support.dart';

export '../../workouts/support.dart' show Clock, Short, kilos;

/// The plans of the approved pictures, with made-up numbers.
const _plans = {
  'push': (
    'Push',
    [
      ('bench_press', 4, Effort(weightGrams: 80000, reps: 8)),
      ('incline_press', 3, Effort(weightGrams: 60000, reps: 10)),
      ('overhead_press', 3, Effort(weightGrams: 45000, reps: 8)),
      ('side_raise', 3, Effort(weightGrams: 10000, reps: 12)),
      ('triceps_pushdown', 3, Effort(weightGrams: 30000, reps: 12)),
    ],
  ),
  'legs': (
    'Legs',
    [
      ('squat', 4, Effort(weightGrams: 100000, reps: 8)),
      ('leg_curl', 3, Effort(weightGrams: 40000, reps: 12)),
    ],
  ),
  // Nobody knows the weight yet; the dips and the plank have no kilos.
  'home': (
    'Home',
    [
      ('bench_press', 2, Effort(reps: 8)),
      ('dips', 2, Effort(reps: 10)),
      ('plank', 1, Effort(seconds: 45)),
    ],
  ),
  'empty': ('Empty', <(String, int, Effort)>[]),
};

Future<void> fillWorkoutPlans(Writer writer) async {
  for (final (index, MapEntry(key: id, value: (name, exercises)))
      in _plans.entries.indexed) {
    await writer.add(
      Plans.table,
      Plan(
        id: id,
        folderId: null,
        name: name,
        position: index,
        created: DateTime.utc(2026, 10),
      ),
    );
    for (final (place, (exercise, sets, target)) in exercises.indexed) {
      await writer.add(
        PlanExercises.table,
        PlanExercise(
          id: '$id $exercise',
          planId: id,
          exerciseId: exercise,
          position: place,
          sets: sets,
          target: target,
          restSeconds: exercise == 'plank' ? 0 : 120,
        ),
      );
    }
  }
}

/// 29 Dec 2026, 18:00 in Berlin.
Clock clockOfToday() =>
    Clock(Moment(DateTime.utc(2026, 12, 29, 17), offsetMinutes: 60));

/// A database with the plans and, if [past], one push and one leg workout on
/// 24 Dec, the legs with warm-ups and notes.
Future<(AppServices, Clock)> openWorkouts(
  WidgetTester tester, {
  bool past = true,
  RestSignal? restSignal,
}) async {
  final clock = clockOfToday();
  final services = await openServices(
    tester,
    fill: fillWorkoutPlans,
    restSignal: restSignal,
    now: clock.call,
  );
  if (past) {
    clock.forward(days: -5);
    final workouts = services.workouts;
    await startPlan(services, 'push');
    for (final reps in [8, 8, 8, 7]) {
      await workouts.next(0, kilos(80, reps));
    }
    for (var i = 0; i < 3; i++) {
      await workouts.next(3, kilos(10, 12));
    }
    clock.forward(minutes: 50);
    await finishRunning(services);
    await startPlan(services, 'legs');
    await workouts.next(0, kilos(40, 10));
    await workouts.next(0, kilos(70, 5));
    for (var i = 0; i < 4; i++) {
      final set = await workouts.next(0, kilos(100, 8));
      if (i == 1) {
        await workouts.change(set.id, SetEntry(set.done, note: 'Belt on'));
      }
    }
    clock.forward(minutes: 40);
    await finishRunning(services);
    clock.now = clockOfToday().now;
  }
  return (services, clock);
}

Future<WorkoutView> startPlan(AppServices services, String plan) async {
  final list = await services.exerciseList;
  await services.workouts.start(
    plan,
    nameOf: (exercise) => list.byKey[exercise.id]!.nameIn('en'),
  );
  return (await services.workouts.running())!;
}

Future<void> finishRunning(AppServices services) async {
  final running = await services.workouts.running();
  await services.workouts.finish(running!.workout.id);
}

/// The rest opens its page (2.3) after a set. This goes back to the workout
/// and lets it run, for tests that are about the sets.
Future<void> leaveRest(WidgetTester tester) async {
  if (find.byType(RestPage).evaluate().isEmpty) return;
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 1100));
}
