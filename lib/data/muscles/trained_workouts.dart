// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/muscles/trained_sets.dart';
import '../columns.dart';
import '../database.dart';
import '../exercises/exercise_library.dart';
import '../exercises/exercise_list.dart';
import '../tables.dart';

extension TrainedWorkoutsStore on JolokiloDatabase {
  /// The workouts of the last [weeks] weeks, whichever plan they came from,
  /// with all that `trained_sets.dart` needs to count them; that also decides
  /// what counts. Older workouts are not read.
  Future<List<TrainedWorkout>> trainedWorkouts(
    ExerciseList list, {
    required Moment now,
    int weeks = weeksShown,
  }) => readTogether((reader) async {
    // The index on the day finds them, so years of training cost nothing.
    const inTime =
        'SELECT id FROM workout WHERE started_day >= ? '
        'AND deleted_utc_ms IS NULL';
    const parts = 'SELECT id FROM workout_exercise WHERE workout_id IN';
    const exercises =
        'SELECT exercise_id FROM workout_exercise WHERE workout_id IN';
    final firstDay = [firstDayOf(now, weeks: weeks)];
    Future<List<Row>> read(String sql) => reader.sql(sql, firstDay);

    final known = knownFrom(
      [
        for (final row in await read(
          'SELECT * FROM exercise WHERE id IN ($exercises ($inTime))',
        ))
          // One that was erased for good only lives on in its workouts.
          if (!(row.deletion?.isErased ?? false)) Exercises.table.recordOf(row),
      ],
      [
        for (final row in await read(
          'SELECT * FROM exercise_muscle '
          'WHERE exercise_id IN ($exercises ($inTime))',
        ))
          MuscleUses.ofExercises.recordOf(row),
      ],
      list,
    );
    final muscles = _by((it) => it.ownerId, [
      for (final row in await read(
        'SELECT * FROM workout_exercise_muscle '
        'WHERE workout_exercise_id IN ($parts ($inTime)) ORDER BY rowid',
      ))
        MuscleUses.ofWorkouts.recordOf(row),
    ]);
    final sets = _by((it) => it.workoutExerciseId, [
      for (final row in await read(
        'SELECT * FROM logged_set WHERE deleted_utc_ms IS NULL '
        'AND workout_exercise_id IN ($parts ($inTime)) ORDER BY position',
      ))
        LoggedSets.table.recordOf(row),
    ]);
    final done = _by((it) => it.workoutId, [
      for (final row in await read(
        'SELECT * FROM workout_exercise WHERE workout_id IN ($inTime) '
        'ORDER BY position, rowid',
      ))
        WorkoutExercises.table.recordOf(row),
    ]);
    return [
      for (final row in await read(
        'SELECT * FROM workout WHERE id IN ($inTime) '
        'ORDER BY started_utc_ms DESC, id',
      ))
        if (Workouts.table.recordOf(row) case final workout)
          TrainedWorkout(workout, [
            for (final it in done[workout.id] ?? const <WorkoutExercise>[])
              TrainedExercise(
                it,
                muscles: muscles[it.id] ?? const [],
                sets: sets[it.id] ?? const [],
                known: known[it.exerciseId],
              ),
          ]),
    ];
  });

  /// Whether there is any set at all that counts, however long ago.
  Future<bool> hasTrained() async => (await read.sql(
    'SELECT 1 FROM workout w JOIN workout_exercise e ON e.workout_id = w.id '
    'JOIN logged_set s ON s.workout_exercise_id = e.id '
    'WHERE w.deleted_utc_ms IS NULL AND s.deleted_utc_ms IS NULL '
    'AND coalesce(s.warmup_by_user, s.is_warmup) = 0 LIMIT 1',
  )).isNotEmpty;
}

Map<String, List<T>> _by<T>(String Function(T) owner, List<T> records) {
  final result = <String, List<T>>{};
  for (final it in records) {
    (result[owner(it)] ??= []).add(it);
  }
  return result;
}
