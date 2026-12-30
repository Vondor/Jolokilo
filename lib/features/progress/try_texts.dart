// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../data/progress/test_store.dart';
import '../../domain/model/records.dart';
import '../../domain/progress/judging.dart';
import '../../domain/progress/open_test.dart';
import '../../domain/progress/plan_change.dart';
import '../../domain/progress/questions.dart';
import '../../domain/progress/test_result.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';

/// Words for what can be tried for eight weeks, and for what came out.
extension TryTexts on AppLocalizations {
  /// What is suggested, and why.
  (String, String) suggestion(SuggestedChange it, {required bool isTooMuch}) =>
      switch (it.change) {
        ProgressChange.moreSets => (tryMoreSets, tryMoreSetsText),
        ProgressChange.moreWeight => (tryMoreWeight, tryMoreWeightText),
        ProgressChange.longerSets => (
          it.places.first.after.effort.seconds == null
              ? tryLongerReps
              : tryLongerSeconds,
          tryLongerText,
        ),
        ProgressChange.fewerSets => (
          tryFewerSets,
          isTooMuch ? tryFewerManyText : tryFewerSetsText,
        ),
      };

  /// What is being tried, in a few words.
  String running(OpenTest test) => switch (test.change) {
    ProgressChange.moreSets => tryRunningSets,
    ProgressChange.moreWeight => tryRunningWeight,
    ProgressChange.longerSets =>
      test.records.first.after.seconds == null
          ? tryRunningReps
          : tryRunningSeconds,
    ProgressChange.fewerSets => tryRunningFewer,
    null => '',
  };

  /// "5 sets instead of 4", "82.5 kg instead of 80 kg"
  String instead(Numbers now, Numbers before) => now.sets != before.sets
      ? trySetsInstead(now.sets, before.sets)
      : tryInstead(
          _changed(now.effort, before.effort),
          _changed(before.effort, now.effort),
        );

  /// The part of [it] that [other] has not.
  String _changed(Effort it, Effort other) =>
      it.weightGrams != other.weightGrams
      ? bodyKilos(Formats(localeName).decimal(it.weightGrams ?? 0, decimals: 3))
      : it.seconds != null
      ? exercisesSecondsDone(it.seconds!)
      : exercisesRepsDone(it.reps ?? 0);

  static Numbers _before(ProgressTest it) =>
      (sets: it.setsBefore ?? 0, effort: it.before);
  static Numbers _after(ProgressTest it) =>
      (sets: it.setsAfter ?? 0, effort: it.after);

  String keep(OpenTest test) => switch (test.change) {
    ProgressChange.moreSets => tryKeepSets,
    ProgressChange.moreWeight => tryKeepWeight,
    ProgressChange.longerSets => tryKeepLonger,
    ProgressChange.fewerSets || null => tryKeepFewer,
  };

  /// "Go back to 4 sets", if that is true for every plan.
  String goBack(List<WayBack> back) {
    final labels = {
      for (final (:record, planName: _) in back)
        record.setsBack != null
            ? tryBackSets(record.setsBack!)
            : tryBackTo(_changed(record.before, record.after)),
    };
    return labels.length == 1 ? labels.single : tryBackAll;
  }

  /// What going back does in each plan, if there are several.
  String? backInPlans(List<WayBack> back) => back.length < 2
      ? null
      : tryBackPlans(
          [
            for (final (:record, :planName) in back)
              tryInPlan(planName, instead(_before(record), _after(record))),
          ].join(', '),
        );

  String outcome(TestOutcome outcome) => switch (outcome) {
    TestOutcome.better => tryBetter,
    TestOutcome.worse => tryWorse,
    TestOutcome.cannotTell => tryCantTell,
  };

  /// What the outcome means, and what it does not.
  String meaning(TestReview it) => switch (it.result.doubt) {
    TestDoubt.pause => tryDoubtPause(breakDays ~/ 7),
    TestDoubt.workouts => tryDoubtWorkouts(
      fewestWorkoutsBefore,
      fewestWorkoutsNow,
    ),
    TestDoubt.direction => progressWhyEquipment,
    _ when !it.wasTried => tryNotDone,
    TestDoubt.hiddenLoad => tryDoubtLoad,
    TestDoubt.tooClose => tryDoubtClose,
    null =>
      it.result.outcome == TestOutcome.better ? tryBetterWhy : tryWorseWhy,
  };
}
