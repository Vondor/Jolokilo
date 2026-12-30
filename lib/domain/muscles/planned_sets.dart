// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';
import '../model/records.dart';
import '../plans/plan_content.dart';
import 'muscle_balance.dart';
import 'set_count.dart';

/// What [folder] plans for one week: each of its plans as often as the user
/// set. [plans] may hold others, too; only those that are in the folder count,
/// not those in the archive or in the bin.
MuscleBalance plannedBalance(Folder folder, Iterable<PlanContent> plans) {
  final counter = BalanceCounter(SetCount.halves);
  for (final PlanContent(:plan, :exercises) in plansThatCount(folder, plans)) {
    for (final PlannedExercise(:planned, :exercise) in exercises) {
      counter.add(
        CountedExercise(
          exerciseId: exercise.id,
          known: exercise,
          copiedName: null,
        ),
        muscles: exercise.muscles,
        sets: planned.sets * plan.timesPerWeek,
        occasion: plan.id,
        workouts: plan.timesPerWeek,
        isNotChecked: exercise.checkState == CheckState.notChecked,
      );
    }
  }
  return counter.result;
}

/// Those of [plans] that belong to the split of [folder].
Iterable<PlanContent> plansThatCount(
  Folder folder,
  Iterable<PlanContent> plans,
) => plans.where(
  (it) =>
      folder.deletion == null &&
      it.plan.folderId == folder.id &&
      it.plan.archived == null &&
      it.plan.deletion == null,
);
