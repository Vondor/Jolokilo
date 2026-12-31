// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../exercises/known_exercise.dart';
import '../model/choices.dart';
import '../model/records.dart';
import 'set_goals.dart';

/// One exercise as it stands in a plan.
final class PlannedExercise {
  const PlannedExercise(this.planned, this.exercise, {required this.goals});

  final PlanExercise planned;

  /// What each of its sets asks for.
  final SetGoals goals;
  final KnownExercise exercise;
}

/// A plan with its exercises in their order.
final class PlanContent {
  const PlanContent(this.plan, this.exercises);

  final Plan plan;
  final List<PlannedExercise> exercises;

  /// What the plan trains: for each muscle the strongest role an exercise gives
  /// it. Computed every time, so a corrected exercise shows at once. How much
  /// it is trained is not said here: a single plan is never "too little".
  Map<TrainedMuscle, MuscleRole> get muscles {
    final strongest = <TrainedMuscle, MuscleRole>{};
    for (final it in exercises) {
      for (final MapEntry(key: muscle, value: role)
          in it.exercise.muscles.entries) {
        final so = strongest[muscle];
        if (so == null || role.index < so.index) strongest[muscle] = role;
      }
    }
    return strongest;
  }

  /// How many of its different exercises have muscles that nobody compared with
  /// studies yet. They are on the picture all the same.
  int get notChecked => {
    for (final it in exercises)
      if (it.exercise.checkState == CheckState.notChecked) it.exercise.id,
  }.length;
}
