// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/records.dart';
import '../../domain/muscles/muscle_balance.dart';
import '../../domain/muscles/set_count.dart';
import '../../domain/muscles/set_limits.dart';
import '../../domain/muscles/trained_sets.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/muscle.dart';

/// A balance as marks of the body picture.
Map<Muscle, MuscleMark> balanceMarks(
  MuscleBalance balance,
  MuscleLimits limits,
) => {
  for (final it in balance.muscles.values)
    Muscle.values.byName(it.muscle.name): markOf(it.level(limits)),
};

MuscleMark markOf(MuscleLevel level) => switch (level) {
  MuscleLevel.nothing => MuscleMark.notTrained,
  MuscleLevel.little => MuscleMark.little,
  MuscleLevel.enough => MuscleMark.enough,
  MuscleLevel.lot => MuscleMark.lot,
};

extension SetCountFormat on Formats {
  /// "14", "10.5" or "20.25"; nothing is rounded.
  String sets(SetCount count) => decimal(count.hundredths, decimals: 2);
}

extension MuscleTexts on AppLocalizations {
  /// "Counted: each plan twice a week", or each by its name if they differ.
  String countedTimes(List<Plan> plans) {
    final times = {for (final it in plans) it.timesPerWeek};
    return plans.length > 1 && times.length == 1
        ? musclesCountedEach(musclesTimes(times.single))
        : musclesCounted(
            [
              for (final it in plans)
                musclesPlanTimes(it.name, musclesTimes(it.timesPerWeek)),
            ].join(', '),
          );
  }

  /// "10.5 sets"
  String setsOf(SetCount count) =>
      musclesSets(count.hundredths / 100, Formats(localeName).sets(count));

  /// "Last 7 days". The number for 14 days is an average, and says so.
  String lastDays(TrainedPeriod period) => switch (period) {
    TrainedPeriod.sevenDays => musclesLastDays(period.days),
    TrainedPeriod.fourteenDays => musclesLastDaysPerWeek(period.days),
  };

  /// "The muscles of 2 exercises are not checked yet: ..."
  String notCheckedOnes(List<CountedExercise> exercises) => musclesNotChecked(
    exercises.length,
    [for (final it in exercises) it.nameIn(localeName)].join(', '),
  );

  /// "Pull and Legs only once in 7 days"; if they differ, a title and a line
  /// that names each plan with both numbers. Null if none was done less often
  /// than wanted.
  (String title, String? line)? doneLess(
    List<PlanTimes> plans,
    TrainedPeriod period,
  ) {
    final less = [
      for (final it in plans)
        if (it.isLessThanWanted) it,
    ];
    if (less.isEmpty) return null;
    final names = [for (final it in less) it.plan.name];
    final together = names.length == 1
        ? names.single
        : exercisesMusclesAnd(
            names.take(names.length - 1).join(', '),
            names.last,
          );
    final done = less.first.done;
    if (less.every((it) => it.done == done)) {
      return (
        done == 0
            ? musclesNotOnce(together, period.days)
            : musclesOnlyTimes(together, musclesTimes(done), period.days),
        null,
      );
    }
    return (
      musclesLessOften,
      musclesLessOftenPlans(
        period.days,
        [
          for (final it in less)
            musclesInsteadOf(
              it.plan.name,
              musclesTimes(it.done),
              musclesTimes(it.wanted),
            ),
        ].join(', '),
      ),
    );
  }
}
