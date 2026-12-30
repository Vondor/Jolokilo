// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// One exercise as the pages about progress show it. What is said comes from
/// `trend.dart`; this only picks the workouts and the number for the chart.
library;

import '../exercises/known_exercise.dart';
import '../model/day.dart';
import '../model/moment.dart';
import '../model/records.dart';
import '../workout/effort_rules.dart';
import 'comparable.dart';
import 'direction_known.dart';
import 'judging.dart';
import 'questions.dart';
import 'trend.dart';

Trend _trendIn(
  KnownExercise exercise,
  List<WorkoutValue> values, {
  required Iterable<ProgressAnswer> answers,
  required Moment now,
}) => trendOf(
  values,
  now: now,
  moreIsStronger: moreMeansStronger(exercise),
  countFrom: countFromDay(answers, now: now),
);

/// One line of the list of all exercises.
final class ExerciseGlance {
  /// [recent] has the workouts of the last [daysThatMatter] days or more. Older
  /// ones change nothing in what the trend says.
  ExerciseGlance(
    this.exercise, {
    required List<DoneInWorkout> recent,
    required this.lastDay,
    required Iterable<ProgressAnswer> answers,
    required Moment now,
  }) : trend = _trendIn(
         exercise,
         valuesOfDone(recent, now: now),
         answers: answers,
         now: now,
       );

  final KnownExercise exercise;
  final Trend trend;

  /// The day of the newest workout with it.
  final String lastDay;

  /// Null if there is a trend.
  Missing? get missing =>
      trend.missing == Missing.workouts && trend.from.isEmpty
      ? Missing.recentWorkouts
      : trend.missing;
}

/// How much of the past the chart shows.
enum ProgressSpan {
  /// As long as the trend looks back.
  months(longDays),
  year(365),
  all(null);

  const ProgressSpan(this.days);

  /// Up to today. Null for no limit.
  final int? days;

  bool has(String day, {required String today}) => switch (days) {
    null => true,
    final days => daysSince(day, today: today) < days,
  };

  /// Those that show something of what was done on [days], and more than the
  /// shorter ones.
  static List<ProgressSpan> usefulFor(
    Iterable<String> days, {
    required String today,
  }) {
    final useful = <ProgressSpan>[];
    var shown = 0;
    for (final span in values) {
      final count = days.where((it) => span.has(it, today: today)).length;
      if (count > shown) useful.add(span);
      shown = count;
    }
    return useful;
  }
}

/// The page of one exercise.
final class ExerciseProgress {
  factory ExerciseProgress(
    KnownExercise exercise, {
    required List<DoneInWorkout> done,
    required Iterable<ProgressAnswer> answers,
    required Moment now,
  }) {
    final values = valuesOfDone(done, now: now);
    return ExerciseProgress._(
      exercise,
      values,
      _trendIn(exercise, values, answers: answers, now: now),
      now.day,
    );
  }

  ExerciseProgress._(this.exercise, this.values, this.trend, this.today);

  final KnownExercise exercise;

  /// Every workout with it that counts, the oldest first.
  final List<WorkoutValue> values;
  final Trend trend;
  final String today;

  /// Whether all that is missing for a trend is time: it began less than
  /// [longDays] days ago, or began again after a break.
  bool get isStillNew =>
      trend.from.isEmpty ||
      daysSince(trend.from.first.day, today: today) < longDays;

  /// Whether older workouts are not compared with those that count.
  bool get beganAgain => trend.from.length < values.length;

  DirectionUnknown? get unknown => whyDirectionUnknown(exercise);

  List<WorkoutValue> valuesIn(ProgressSpan span) => [
    for (final it in values)
      if (span.has(it.day, today: today)) it,
  ];

  /// Those that show something, and more than the shorter ones.
  late final List<ProgressSpan> spans = ProgressSpan.usefulFor([
    for (final it in values) it.day,
  ], today: today);

  /// The number the dots stand for: the one the trend was seen in. Without a
  /// known direction an estimated maximum would be made up, so it is what was
  /// logged.
  Measure measureIn(ProgressSpan span) {
    if (trend.measure case final measure?) return measure;
    final shown = valuesIn(span);
    return unknown != null && shown.last.best.weightGrams != null
        ? Measure.weight
        : measuresFor(shown).first;
  }

  /// How many sets count as what, or null for an exercise in seconds.
  Map<SetWord, int>? setsIn(ProgressSpan span) {
    final reps = [
      for (final it in valuesIn(span))
        for (final done in it.done) ?done.reps,
    ];
    if (reps.isEmpty) return null;
    return {
      for (final word in SetWord.values)
        word: reps.where((it) => SetWord.of(it) == word).length,
    };
  }
}
