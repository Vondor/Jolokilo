// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/records.dart';
import '../../domain/plans/set_goals.dart';
import '../../domain/workout/workout_view.dart';
import '../database.dart';
import '../tables.dart';

/// Setting: the exercise the user is at, so that a killed app opens it again.
const openExerciseSetting = 'open_workout_exercise';

/// Setting: the rest that ran when the newest set was logged, so that taking
/// the set back brings the rest back, too.
const replacedRestSetting = 'replaced_rest';

/// Setting of the user, on until it is "false": the rest starts with the set.
const restStartsSetting = 'rest_starts_by_itself';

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

  /// Every set of the workout that is not in the bin.
  Future<List<LoggedSet>> keptSetsOf(String workoutId) async => [
    for (final it in await exercisesOf(workoutId))
      ...(await setsOf(it.id)).where((it) => it.deletion == null),
  ];

  Future<List<WorkoutExercise>> exercisesOf(String workoutId) => all(
    WorkoutExercises.table,
    where: [WorkoutExercises.workoutId(workoutId)],
    orderBy: 'position, rowid',
  );

  /// What the plan asked for in each set when the workout started. Null for an
  /// exercise that was added during it.
  Future<SetGoals?> goalsOf(WorkoutExercise exercise) async =>
      switch (exercise.planned) {
        null => null,
        PlannedCopy(:final sets, :final target) => SetGoals.stored(
          sets,
          target,
          await all(
            SetGoalRows.ofWorkouts,
            where: [
              {SetGoalRows.ofWorkouts.key: exercise.id},
            ],
          ),
        ),
      };

  /// The rest that runs, unless the set it followed was removed.
  Future<RunningRest?> restOf(String workoutId) async {
    final rest = await one(RunningRests.table, workoutId);
    if (rest == null) return null;
    final set = await one(LoggedSets.table, rest.setId);
    return set == null || set.deletion != null ? null : rest;
  }

  Future<WorkoutView> view(Workout workout) async {
    final isRunning = workout.ended == null;
    final views = [
      for (final exercise in await exercisesOf(workout.id))
        ExerciseView(
          exercise,
          muscles: await all(
            MuscleUses.ofWorkouts,
            where: [
              {'workout_exercise_id': exercise.id},
            ],
            orderBy: 'rowid',
          ),
          goals: await goalsOf(exercise),
          allSets: await setsOf(exercise.id),
          lastTime: await lastTimeOf(exercise, workout),
        ),
    ];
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

  /// The newest workout before [workout] with the same plan in which this
  /// exercise has a set that counts; if there is none, the newest with any
  /// other plan. If it comes twice today, the second time asks for the second
  /// time then; there may be none.
  Future<LastTime?> lastTimeOf(
    WorkoutExercise exercise,
    Workout workout,
  ) async {
    final exerciseId = exercise.exerciseId;
    if (exerciseId == null) return null;
    final sameToday = [
      for (final it in await exercisesOf(workout.id))
        if (it.exerciseId == exerciseId) it.id,
    ];
    final found = await sql(
      'SELECT e.* FROM workout_exercise e JOIN workout w '
      'ON w.id = e.workout_id '
      "WHERE e.exercise_id = ? AND e.kind = ? AND w.state = 'finished' "
      'AND w.deleted_utc_ms IS NULL AND w.started_utc_ms < ? '
      'AND EXISTS (SELECT 1 FROM logged_set s '
      'WHERE s.workout_exercise_id = e.id AND s.deleted_utc_ms IS NULL '
      'AND coalesce(s.warmup_by_user, s.is_warmup) = 0) '
      'AND (SELECT count(*) FROM workout_exercise b '
      'WHERE b.workout_id = e.workout_id AND b.exercise_id = e.exercise_id '
      'AND (b.position < e.position '
      'OR (b.position = e.position AND b.rowid < e.rowid))) = ? '
      'ORDER BY coalesce(w.plan_id = ?, 0) DESC, w.started_utc_ms DESC LIMIT 1',
      [
        exerciseId,
        exercise.kind.stored,
        workout.started.utc.millisecondsSinceEpoch,
        sameToday.indexOf(exercise.id),
        workout.planId,
      ],
    );
    if (found.isEmpty) return null;
    final then = WorkoutExercises.table.recordOf(found.single);
    final before = (await one(Workouts.table, then.workoutId))!;
    return LastTime(
      before,
      then,
      [...(await setsOf(then.id)).where((it) => it.deletion == null)],
      goals: await goalsOf(then),
      isElsewhere: before.planId != workout.planId,
    );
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
