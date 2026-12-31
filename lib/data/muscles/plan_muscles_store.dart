// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/choices.dart';
import '../../domain/model/moment.dart';
import '../../domain/muscles/plan_muscles.dart';
import '../columns.dart';
import '../database.dart';
import '../tables.dart';

const _muscle = ChoiceField<TrainedMuscle?>('muscle');
const _role = ChoiceField<MuscleRole?>('role');
const _sets = Field<int>('sets');

extension PlanMusclesStore on JolokiloDatabase {
  /// Every finished workout with this plan, also from the archive or the bin.
  /// The muscles are the copies in the workouts, so nothing in the past changes
  /// with the plan. Null if the plan was erased for good.
  Future<PlanMuscles?> musclesOfPlan(String planId, {required Moment now}) =>
      readTogether((reader) async {
        final plan = await reader.one(Plans.table, planId);
        if (plan == null || (plan.deletion?.isErased ?? false)) return null;
        return PlanMuscles(plan, [
          for (final row in await reader.sql(
            'SELECT w.id, w.started_utc_ms, w.started_offset_min, '
            'w.started_day, m.muscle, m.role, COUNT(*) AS sets '
            'FROM workout w '
            'JOIN workout_exercise e ON e.workout_id = w.id '
            'JOIN logged_set s ON s.workout_exercise_id = e.id '
            'LEFT JOIN workout_exercise_muscle m '
            'ON m.workout_exercise_id = e.id '
            "WHERE w.plan_id = ? AND w.state = 'finished' "
            'AND w.deleted_utc_ms IS NULL AND w.started_utc_ms <= ? '
            'AND s.deleted_utc_ms IS NULL '
            'AND COALESCE(s.warmup_by_user, s.is_warmup) = 0 '
            'GROUP BY w.id, m.muscle, m.role',
            [planId, now.utc.millisecondsSinceEpoch],
          ))
            (
              workoutId: row.value(Workouts.id),
              started: row.moment(Workouts.started),
              muscle: row.choiceOrNull(_muscle, TrainedMuscle.values),
              role: row.choiceOrNull(_role, MuscleRole.values),
              sets: row.value(_sets),
            ),
        ]);
      });
}
