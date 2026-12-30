// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/choices.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/progress/comparable.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../domain/progress/trend.dart';
import '../columns.dart';
import '../database.dart';
import '../exercises/exercise_library.dart';
import '../exercises/exercise_list.dart';
import '../tables.dart';

/// Joins the sets that count: finished workouts that are not in the bin, not
/// from the future, without warm-ups.
const _counting =
    'FROM workout w '
    'JOIN workout_exercise e ON e.workout_id = w.id '
    'JOIN logged_set s ON s.workout_exercise_id = e.id '
    "WHERE w.state = 'finished' AND w.deleted_utc_ms IS NULL "
    'AND w.started_utc_ms <= ? AND s.deleted_utc_ms IS NULL '
    'AND COALESCE(s.warmup_by_user, s.is_warmup) = 0';

const _columns =
    'SELECT e.exercise_id, e.kind, s.weight_g, s.reps, s.duration_s, w.id, '
    'w.started_utc_ms, w.started_offset_min, w.started_day';

/// What the pages about progress ask.
extension ProgressQueries on JolokiloDatabase {
  /// Every exercise that was trained, the one done last on top. Read are the
  /// sets of the last [daysThatMatter] days and one line for each exercise, so years
  /// of workouts change little.
  Future<List<ExerciseGlance>> progressOfAll(
    ExerciseList list, {
    required Moment now,
  }) => readTogether((reader) async {
    final time = now.utc.millisecondsSinceEpoch;
    final last = {
      for (final row in await reader.sql(
        // SQLite takes the other columns from the row with the maximum, as long
        // as there is no second MIN or MAX.
        'SELECT e.exercise_id, w.started_day, MAX(w.started_utc_ms) $_counting '
        'AND e.exercise_id IS NOT NULL GROUP BY e.exercise_id '
        'ORDER BY MAX(w.started_utc_ms) DESC, e.position, e.exercise_id',
        [time],
      ))
        row.value(_exerciseId): row.value(_startedDay),
    };
    if (last.isEmpty) return const [];
    // A day more than needed, because days are those of the place.
    final since = now.utc.subtract(const Duration(days: daysThatMatter + 1));
    final recent = _byExercise(
      await reader.sql(
        '$_columns $_counting AND w.started_day >= ? '
        'AND e.exercise_id IS NOT NULL',
        [time, since.toIso8601String().split('T').first],
      ),
    );
    final answers = <String?, List<ProgressAnswer>>{};
    for (final it in await reader.all(ProgressAnswers.table)) {
      (answers[it.exerciseId] ??= []).add(it);
    }
    final known = knownFrom(
      [
        for (final row in await reader.sql(
          'SELECT * FROM exercise WHERE deleted_utc_ms IS NULL '
          'AND id IN (SELECT exercise_id FROM workout_exercise)',
        ))
          Exercises.table.recordOf(row),
      ],
      const [],
      list,
    );
    return [
      for (final MapEntry(key: id, value: day) in last.entries)
        if (known[id] case final exercise?)
          ExerciseGlance(
            exercise,
            recent: recent[id] ?? const [],
            lastDay: day,
            answers: answers[id] ?? const [],
            now: now,
          ),
    ];
  });

  /// Null if the exercise was erased for good.
  Future<ExerciseProgress?> progressOf(
    String exerciseId,
    ExerciseList list, {
    required Moment now,
  }) async {
    final exercise = await knownExercise(exerciseId, list);
    if (exercise == null) return null;
    return readTogether((reader) async {
      final rows = await reader.sql(
        '$_columns $_counting AND e.exercise_id = ?',
        [now.utc.millisecondsSinceEpoch, exerciseId],
      );
      return ExerciseProgress(
        exercise,
        done: _byExercise(rows)[exerciseId] ?? const [],
        answers: await reader.all(
          ProgressAnswers.table,
          where: [ProgressAnswers.exerciseId(exerciseId)],
        ),
        now: now,
      );
    });
  }
}

const _exerciseId = Field<String>('exercise_id');
const _startedDay = Field<String>('started_day');

/// One entry for each exercise and workout, also if the workout has the
/// exercise twice.
Map<String, List<DoneInWorkout>> _byExercise(List<Row> rows) {
  final all = <String, Map<String, DoneInWorkout>>{};
  for (final row in rows) {
    final String workout = row.value(Workouts.id);
    ((all[row.value<String>(_exerciseId)] ??= {})[workout] ??= (
      workoutId: workout,
      started: row.moment(Workouts.started),
      kind: row.choice(WorkoutExercises.kind, ExerciseKind.values),
      done: [],
    )).done.add(row.effort(LoggedSets.done));
  }
  return {
    for (final MapEntry(:key, :value) in all.entries)
      key: value.values.toList(),
  };
}
