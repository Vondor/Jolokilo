// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../domain/model/moment.dart';
import '../../domain/progress/comparable.dart';
import '../../domain/progress/direction_known.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../domain/progress/judging.dart';
import '../../domain/progress/trend.dart';
import '../../domain/workout/effort_rules.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workout/parts/workout_texts.dart';

/// Words for what the rules about progress say.
extension ProgressTexts on AppLocalizations {
  static int _monthsOf(Trend trend) => (trend.days / 30.4).round();

  /// Below the name in the list of all exercises.
  String glance(
    BuildContext context,
    ExerciseGlance it, {
    required Moment now,
  }) => switch (it.trend.state) {
    TrendState.rising => progressStronger,
    TrendState.falling => progressWeaker,
    TrendState.flat => progressFlat(_monthsOf(it.trend)),
    TrendState.notEnough => switch (it.missing!) {
      Missing.workouts || Missing.time => progressNotEnough,
      Missing.recentWorkouts => progressLastDay(
        dateOf(context, it.lastDay, now: now),
      ),
      Missing.direction => progressNotJudged,
      Missing.steadiness ||
      Missing.sameWay ||
      Missing.hiddenLoad ||
      Missing.changedTraining => progressUnclear,
    },
  };

  /// Null if the rules say nothing; then [whyNoTrend] says why.
  String? trendSentence(Trend trend) => switch (trend.state) {
    TrendState.rising => progressStrongerHere,
    // Only what was logged is known, not why.
    TrendState.falling => progressWeakerHere,
    TrendState.flat => progressFlatHere(_monthsOf(trend)),
    TrendState.notEnough => null,
  };

  /// Below a chart that may show years, while a trend is only about the last
  /// 3 months: each reason has to be true for both.
  (String, String) whyNoTrend(
    ExerciseProgress progress, {
    required String Function(String day) date,
  }) {
    // "Yet" only for those who get further by waiting.
    final title = progress.isStillNew ? progressNoTrendYet : progressNoTrend;
    return switch (progress.trend.missing!) {
      Missing.direction => (
        progressNoStatement,
        switch (progress.unknown!) {
          DirectionUnknown.ownExercise => progressWhyOwn,
          DirectionUnknown.bandOrHelp => progressWhyBand,
          DirectionUnknown.loadNotLogged => progressWhyLoad,
          DirectionUnknown.equipment => progressWhyEquipment,
        },
      ),
      Missing.workouts => (
        title,
        progressWhyWorkouts(fewestWorkouts, breakDays ~/ 7),
      ),
      Missing.recentWorkouts => (title, progressWhyRecent(breakDays ~/ 7)),
      Missing.time => (
        title,
        [
          progressWhyTime(date(progress.trend.from.first.day)),
          if (progress.beganAgain) progressWhyAgain(breakDays ~/ 7),
        ].join(' '),
      ),
      Missing.steadiness => (title, progressWhySteadiness),
      Missing.sameWay => (title, progressWhySameWay),
      Missing.hiddenLoad => (title, progressWhyHiddenLoad),
      Missing.changedTraining => (title, weakerChanged),
    };
  }

  /// What the big result on top is, and when it was.
  String bestSetOn(WorkoutValue value, String day) =>
      value.best.weightGrams != null
      ? progressHeaviest(day)
      : value.best.seconds != null
      ? progressLongest(day)
      : progressMost(day);

  /// What the dots stand for.
  String measureName(Measure measure, {required bool hasWeight}) =>
      switch (measure) {
        Measure.estimatedMax || Measure.weightWithReps => progressMax,
        Measure.weight => progressWeight,
        Measure.reps => hasWeight ? progressReps : progressRepsOnly,
        Measure.seconds => progressSeconds,
      };

  /// The number of a dot: "107.7 kg", "12 reps".
  String measured(Measure measure, double value) => switch (measure) {
    Measure.reps => exercisesRepsDone(value.round()),
    Measure.seconds => exercisesSecondsDone(value.round()),
    // An estimate is not exact to the gram.
    _ => bodyKilos(
      Formats(localeName).decimal(
        measure == Measure.weight ? value.round() : (value / 100).round() * 100,
        decimals: 3,
      ),
    ),
  };

  String spanName(ProgressSpan span) => switch (span) {
    ProgressSpan.months => progressSpanMonths,
    ProgressSpan.year => progressSpanYear,
    ProgressSpan.all => progressSpanAll,
  };

  String setWord(SetWord word) => switch (word) {
    SetWord.maxStrength => progressStrength,
    SetWord.muscleBuilding => progressBuilding,
    SetWord.endurance => progressEndurance,
  };

  String setWordRange(SetWord word) {
    final next = SetWord.values.elementAtOrNull(word.index + 1);
    return next == null
        ? progressRepsFrom(word.fromReps)
        : progressRepsRange(word.fromReps, next.fromReps - 1);
  }
}
