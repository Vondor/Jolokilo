// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/workout/workout_view.dart';
import '../database.dart';
import '../tables.dart';

/// Setting: the exercise the user is at, so that a killed app opens it again.
const openExerciseSetting = 'open_workout_exercise';

/// One finished workout in a list.
final class PastWorkout {
  const PastWorkout(this.workout, {required this.sets});
  final Workout workout;

  /// Without warm-ups.
  final int sets;
}

/// The questions to the database about workouts.
extension WorkoutQueries on Reader {
  Future<Workout?> runningWorkout() async =>
      (await all(Workouts.table, where: [Workouts.ended(null)])).firstOrNull;

  /// In their order, with those in the bin.
  Future<List<LoggedSet>> setsOf(String workoutExerciseId) => all(
    LoggedSets.table,
    where: [LoggedSets.workoutExerciseId(workoutExerciseId)],
    orderBy: 'position, logged_utc_ms',
    bin: Bin.included,
  );

  Future<List<WorkoutExercise>> exercisesOf(String workoutId) => all(
    WorkoutExercises.table,
    where: [WorkoutExercises.workoutId(workoutId)],
    orderBy: 'position, rowid',
  );

  /// The rest that runs, unless the set it followed was removed.
  Future<RunningRest?> restOf(String workoutId) async {
    final rest = await one(RunningRests.table, workoutId);
    if (rest == null) return null;
    final set = await one(LoggedSets.table, rest.setId);
    return set == null || set.deletion != null ? null : rest;
  }

  Future<WorkoutView> view(Workout workout) async {
    final isRunning = workout.ended == null;
    final exercises = await exercisesOf(workout.id);
    final seen = <String, int>{};
    final views = <ExerciseView>[];
    for (final exercise in exercises) {
      final exerciseId = exercise.exerciseId;
      LastTime? lastTime;
      if (exerciseId != null) {
        final turn = seen[exerciseId] ?? 0;
        seen[exerciseId] = turn + 1;
        lastTime = await _lastTime(exercise, exerciseId, turn, workout.started);
      }
      views.add(
        ExerciseView(
          exercise,
          muscles: await all(
            MuscleUses.ofWorkouts,
            where: [
              {'workout_exercise_id': exercise.id},
            ],
            orderBy: 'rowid',
          ),
          allSets: await setsOf(exercise.id),
          lastTime: lastTime,
          isRunning: isRunning,
        ),
      );
    }
    final open = isRunning ? await setting(openExerciseSetting) : null;
    return WorkoutView(
      workout: workout,
      exercises: views,
      rest: isRunning ? await restOf(workout.id) : null,
      open: isRunning
          ? views.where((it) => it.exercise.id == open).firstOrNull ??
                views.firstOrNull
          : null,
    );
  }

  /// [turn] counts how often the exercise came before in the same workout: the
  /// second time today is compared with the second time then, if there was one.
  Future<LastTime?> _lastTime(
    WorkoutExercise exercise,
    String exerciseId,
    int turn,
    Moment before,
  ) async {
    const hasRealSet =
        'EXISTS (SELECT 1 FROM logged_set s WHERE s.workout_exercise_id = e.id '
        'AND s.deleted_utc_ms IS NULL '
        'AND coalesce(s.warmup_by_user, s.is_warmup) = 0)';
    final newest = await sql(
      'SELECT w.id FROM workout w JOIN workout_exercise e '
      'ON e.workout_id = w.id '
      "WHERE e.exercise_id = ? AND e.kind = ? AND w.state = 'finished' "
      'AND w.deleted_utc_ms IS NULL AND w.started_utc_ms < ? '
      'AND $hasRealSet ORDER BY w.started_utc_ms DESC LIMIT 1',
      [exerciseId, exercise.kind.stored, before.utc.millisecondsSinceEpoch],
    );
    if (newest.isEmpty) return null;
    final workoutId = newest.single.value(Workouts.id);
    final found = await sql(
      'SELECT e.* FROM workout_exercise e WHERE e.workout_id = ? '
      'AND e.exercise_id = ? AND e.kind = ? AND $hasRealSet '
      'ORDER BY e.position, e.rowid',
      [workoutId, exerciseId, exercise.kind.stored],
    );
    final row = found[turn < found.length ? turn : found.length - 1];
    final then = WorkoutExercises.table.recordOf(row);
    final sets = await setsOf(then.id);
    return LastTime((await one(Workouts.table, workoutId))!, then, [
      ...sets.where((it) => it.deletion == null),
    ]);
  }

  /// Newest first. A workout whose sets were all removed is left out.
  Future<List<PastWorkout>> pastWorkouts({int? limit, DateTime? before}) async {
    final rows = await sql(
      'SELECT w.*, (SELECT count(*) FROM workout_exercise e '
      'JOIN logged_set s ON s.workout_exercise_id = e.id '
      'WHERE e.workout_id = w.id AND s.deleted_utc_ms IS NULL '
      'AND coalesce(s.warmup_by_user, s.is_warmup) = 0) AS real_sets '
      "FROM workout w WHERE w.state = 'finished' AND w.deleted_utc_ms IS NULL "
      '${before == null ? '' : 'AND w.started_utc_ms < ? '}'
      'AND EXISTS (SELECT 1 FROM workout_exercise e '
      'JOIN logged_set s ON s.workout_exercise_id = e.id '
      'WHERE e.workout_id = w.id AND s.deleted_utc_ms IS NULL) '
      'ORDER BY w.started_utc_ms DESC, w.id LIMIT ?',
      [?before?.millisecondsSinceEpoch, limit ?? -1],
    );
    return [
      for (final row in rows)
        PastWorkout(
          Workouts.table.recordOf(row),
          sets: row.columns['real_sets']! as int,
        ),
    ];
  }
}
