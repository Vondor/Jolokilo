// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../data/share/share_file.dart';
import '../../domain/share/shared_plans.dart';
import '../../l10n/generated/app_localizations.dart';

extension ShareTexts on AppLocalizations {
  /// "5 exercises, 16 sets".
  String sharedPlanContent(SharedPlan plan) => plan.exercises.isEmpty
      ? plansNoExercises
      : plansContent(
          commonExercises(plan.exercises.length),
          commonSets(plan.exercises.fold(0, (sum, it) => sum + it.goals.sets)),
        );

  /// Why a file is not taken. Null: it could not be read at all.
  String whyNotTaken(ShareProblem? problem) => switch (problem) {
    null => shareNotRead,
    ShareProblem.notPlans => shareNotPlans,
    ShareProblem.isBackup => shareIsBackup(tabsMore, backupTitle),
    ShareProblem.isExport => shareIsExport(shareRow),
    ShareProblem.broken => shareBroken,
    ShareProblem.tooBig => shareTooBig,
    ShareProblem.newer => shareNewer,
    ShareProblem.empty => shareEmpty,
  };
}
