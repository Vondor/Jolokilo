// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import '../../data/progress/test_store.dart';
import '../../domain/model/records.dart';
import '../../domain/progress/comparable.dart';
import '../../domain/progress/judging.dart';
import '../../domain/progress/open_test.dart';
import '../../domain/progress/plan_change.dart';
import '../../domain/progress/questions.dart';
import '../../domain/progress/test_result.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workout/parts/workout_texts.dart';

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

  /// All that changes at one place: "5 sets instead of 4", "82.5 kg instead of
  /// 80 kg". If the plan says something else than what the user does, also
  /// where the suggestion comes from.
  String changeAt(PlaceChange it) {
    final PlaceChange(:base, :before, :after) = it;
    if (before.sets != after.sets) {
      final change = trySetsInstead(after.sets, before.sets);
      return base.sets == before.sets
          ? change
          : trySetsLately(change, commonSets(base.sets));
    }
    final done = base.effort, plan = before.effort;
    final (now, was) = _difference(after.effort, plan);
    if (done.weightGrams != plan.weightGrams) {
      return tryYouDid(
        tryInstead(_whole(after.effort), _whole(plan)),
        _whole(done),
      );
    }
    final change = tryInstead(now, was);
    final isFromPlan =
        after.effort.weightGrams != plan.weightGrams ||
        done.reps == plan.reps && done.seconds == plan.seconds;
    return isFromPlan ? change : tryYouDid(change, _amount(done));
  }

  /// What is different in two efforts, the same part of both.
  (String, String) _difference(Effort a, Effort b) {
    final sameAmount = a.reps == b.reps && a.seconds == b.seconds;
    if (a.weightGrams == b.weightGrams) return (_amount(a), _amount(b));
    return sameAmount && a.weightGrams != null && b.weightGrams != null
        ? (_kilos(a.weightGrams!), _kilos(b.weightGrams!))
        : (_whole(a), _whole(b));
  }

  String _kilos(int grams) =>
      bodyKilos(Formats(localeName).decimal(grams, decimals: 3));

  String _amount(Effort it) => it.reps == null && it.seconds == null
      ? tryNoNumbers
      : it.seconds != null
      ? exercisesSecondsDone(it.seconds!)
      : exercisesRepsDone(it.reps!);

  String _whole(Effort it) => switch (it) {
    Effort(weightGrams: final grams?, reps: null) => _kilos(grams),
    Effort(weightGrams: _?) => effortUnbroken(it),
    _ => _amount(it),
  };

  String keep(OpenTest test) => switch (test.change) {
    ProgressChange.moreSets => tryKeepSets,
    ProgressChange.moreWeight => tryKeepWeight,
    ProgressChange.longerSets => tryKeepLonger,
    ProgressChange.fewerSets || null => tryKeepFewer,
  };

  /// "Go back to 4 sets", if that is true for every plan.
  String goBack(WaysBack back) {
    final labels = {
      for (final (:record, planName: _, isArchived: _, isInBin: _)
          in back.changes)
        record.setsBack != null
            ? tryBackSets(record.setsBack!)
            : tryBackTo(_difference(record.before, record.after).$1),
    };
    return labels.length == 1 ? labels.single : tryBackAll;
  }

  /// What going back does, where the button alone does not say it: in several
  /// plans, in one that is out of sight, and what stays as the user made it.
  List<String> aboutBack(WaysBack back) {
    final WaysBack(:changes, :changedByUser) = back;
    final isPlain =
        changes.length == 1 &&
        !changes.single.isArchived &&
        !changes.single.isInBin;
    return [
      if (changes.isEmpty)
        tryNoWayBack
      else if (!isPlain)
        tryBackPlans(
          changes.length,
          [for (final it in changes) tryInPlan(_planOf(it), _backAt(it))]
              .join(', '),
        ),
      if (changedByUser.isNotEmpty) tryLeftAlone(changedByUser.join(', ')),
    ];
  }

  String _planOf(WayBack it) => it.isInBin
      ? tryInBin(it.planName)
      : it.isArchived
      ? tryInArchive(it.planName)
      : it.planName;

  String _backAt(WayBack it) {
    final record = it.record;
    if (record.setsBack case final sets?) {
      return trySetsInstead(sets, record.setsAfter ?? 0);
    }
    final (now, was) = _difference(record.before, record.after);
    return tryInstead(now, was);
  }

  /// Two averages. If [mustDiffer], because one is said to be more, they are
  /// written as exactly as it takes to see that.
  (String, String) beforeAndNow(
    Measure measure,
    double before,
    double now, {
    required bool mustDiffer,
  }) {
    final isKilos = switch (measure) {
      Measure.reps || Measure.seconds => false,
      _ => true,
    };
    // Kilos come in grams; the others are looked at in thousandths, too.
    final unit = isKilos ? 1 : 1000;
    // An average is not exact to the gram. For light weights a kilo is a lot.
    final isFine = isKilos && min(before, now) < 50000;
    (int, int) rounded(int step) => (
      (before * unit / step).round() * step,
      (now * unit / step).round() * step,
    );
    final steps = [if (!isFine) 1000, 100, 10, 1];
    final (a, b) = steps
        .map(rounded)
        .firstWhere(
          (it) => !mustDiffer || it.$1 != it.$2,
          orElse: () => rounded(1),
        );
    String written(int thousandths) {
      final number = Formats(localeName).decimal(thousandths, decimals: 3);
      final whole = thousandths % 1000 == 0 ? thousandths ~/ 1000 : null;
      return switch (measure) {
        Measure.reps when whole != null => exercisesRepsDone(whole),
        Measure.reps => tryRepsPart(number),
        Measure.seconds when whole != null => exercisesSecondsDone(whole),
        Measure.seconds => trySecondsPart(number),
        _ => bodyKilos(number),
      };
    }

    return (written(a), written(b));
  }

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
