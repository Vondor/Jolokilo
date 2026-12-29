// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Made-up plans for the workout tests. No Flutter here, the child process
/// runs without it.
library;

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';

import '../data/support.dart';

String nameOf(Exercise exercise) => 'Name of ${exercise.id}';

Effort kilos(num kilos, int reps) =>
    Effort(weightGrams: (kilos * 1000).round(), reps: reps);

/// A folder with "Push": bench press 3 sets, dips 2, plank 2; and "Chest",
/// which has the bench press, too.
Future<void> addPlans(JolokiloDatabase database) => database.write((it) async {
  await it.add(
    Folders.table,
    const Folder(id: 'folder', name: 'Split', position: 0, isCurrent: true),
  );
  for (final (id, kind) in [
    ('bench_press', ExerciseKind.weightAndReps),
    ('dips', ExerciseKind.reps),
    ('plank', ExerciseKind.seconds),
  ]) {
    await it.add(
      Exercises.table,
      Exercise(id: id, kind: kind, checkState: CheckState.guess),
    );
  }
  await it.add(
    Exercises.table,
    const Exercise(
      id: 'own',
      ownName: 'Curl on the red machine',
      kind: ExerciseKind.weightAndReps,
    ),
  );
  for (final use in const [
    MuscleUse('bench_press', TrainedMuscle.chest, MuscleRole.main),
    MuscleUse('bench_press', TrainedMuscle.triceps, MuscleRole.helping),
    MuscleUse('dips', TrainedMuscle.triceps, MuscleRole.main),
    MuscleUse('own', TrainedMuscle.biceps, MuscleRole.main),
    MuscleUse('own', TrainedMuscle.neck, MuscleRole.light),
  ]) {
    await it.add(MuscleUses.ofExercises, use);
  }
  for (final (id, name) in [('push', 'Push'), ('chest', 'Chest')]) {
    await it.add(
      Plans.table,
      Plan(
        id: id,
        folderId: 'folder',
        name: name,
        position: 0,
        created: utc('2026-10-01T12:00:00'),
      ),
    );
  }
  for (final (plan, exercise, position, sets, target, rest) in [
    // Not in their order, on purpose.
    ('push', 'plank', 2, 2, const Effort(seconds: 40), 0),
    ('push', 'bench_press', 0, 3, kilos(80, 8), 120),
    ('push', 'dips', 1, 2, const Effort(reps: 10), 90),
    ('chest', 'bench_press', 0, 4, kilos(60, 15), 60),
  ]) {
    await it.add(
      PlanExercises.table,
      PlanExercise(
        id: '$plan $exercise',
        planId: plan,
        exerciseId: exercise,
        position: position,
        sets: sets,
        target: target,
        restSeconds: rest,
        numbersChanged: exercise == 'bench_press'
            ? utc('2026-10-01T12:00:00')
            : null,
      ),
    );
  }
});

/// A clock the test sets.
final class Clock {
  Clock(this.now);
  Moment now;
  Moment call() => now;
  void forward({
    int days = 0,
    int hours = 0,
    int minutes = 0,
    int seconds = 0,
  }) => now = Moment(
    now.utc.add(
      Duration(days: days, hours: hours, minutes: minutes, seconds: seconds),
    ),
    offsetMinutes: now.offsetMinutes,
  );
}

extension Short on WorkoutService {
  Future<WorkoutView> begin(String plan) async {
    await start(plan, nameOf: nameOf);
    return (await running())!;
  }

  /// Logs into the next free place.
  Future<LoggedSet> next(int exercise, Effort done, {bool? warmup}) async {
    final it = (await running())!.exercises[exercise];
    final outcome = await log(
      it.exercise.id,
      place: it.next.place,
      entry: SetEntry(done, warmupByUser: warmup),
    );
    return (outcome as SetStored).set;
  }
}
