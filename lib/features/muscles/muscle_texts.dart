// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/records.dart';
import '../../domain/muscles/muscle_balance.dart';
import '../../domain/muscles/set_limits.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/muscle.dart';

/// A balance as marks of the body picture.
Map<Muscle, MuscleMark> balanceMarks(
  MuscleBalance balance,
  MuscleLimits limits,
) => {
  for (final it in balance.muscles.values)
    Muscle.values.byName(it.muscle.name): switch (it.level(limits)) {
      MuscleLevel.nothing => MuscleMark.notTrained,
      MuscleLevel.little => MuscleMark.little,
      MuscleLevel.enough => MuscleMark.enough,
      MuscleLevel.lot => MuscleMark.lot,
    },
};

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
}
