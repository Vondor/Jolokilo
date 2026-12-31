// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/records.dart';
import '../../domain/plans/set_goals.dart';
import '../database.dart';
import '../tables.dart';

/// An exercise of a plan with the goals of its sets.
typedef PlanRow = ({PlanExercise row, SetGoals goals});

extension PlanGoals on Reader {
  Future<PlanRow> withGoals(PlanExercise row) async => (
    row: row,
    goals: SetGoals.stored(row.sets, row.target, await goalRowsOf(row.id)),
  );

  /// As they are stored, for a copy; none if all sets have the same goal.
  Future<List<SetGoal>> goalRowsOf(String planExerciseId) => all(
    SetGoalRows.ofPlans,
    where: [
      {SetGoalRows.ofPlans.key: planExerciseId},
    ],
    orderBy: 'position',
  );
}

extension PlanGoalsWriter on Writer {
  /// Adds a new place with what each of its sets asks for, which counts instead
  /// of the sets and the target of [row].
  Future<void> addWithGoals(PlanExercise row, SetGoals goals) async {
    await add(
      PlanExercises.table,
      PlanExercise(
        id: row.id,
        planId: row.planId,
        exerciseId: row.exerciseId,
        position: row.position,
        sets: goals.sets,
        target: goals.target,
        restSeconds: row.restSeconds,
        weightInAllPlans: row.weightInAllPlans,
        numbersChanged: row.numbersChanged,
      ),
    );
    await _addOwn(row.id, goals);
  }

  /// Stores the number of sets and what each of them asks for. The one way to
  /// change them, so that the exercise and its rows always fit together.
  Future<void> setGoals(String planExerciseId, SetGoals goals) async {
    await change(PlanExercises.table, planExerciseId, [
      PlanExercises.sets(goals.sets),
      PlanExercises.target(goals.target),
    ]);
    await erase(SetGoalRows.ofPlans, planExerciseId);
    await _addOwn(planExerciseId, goals);
  }

  Future<void> _addOwn(String planExerciseId, SetGoals goals) =>
      addAll(SetGoalRows.ofPlans, [
        for (final MapEntry(key: place, value: goal) in goals.own.entries)
          SetGoal(planExerciseId, place, goal),
      ]);
}
