// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// How long a workout took, and how long the next one will probably take. The
/// rule in words is in `docs/WORKOUT_RULES.md`, "About how long".
library;

import 'dart:math';

import '../model/records.dart';
import '../plans/set_goals.dart';

/// Longer than any workout. Whoever forgets to finish one and does it the next
/// day has not trained all night. Our own choice.
const _longest = Duration(hours: 6);

/// Whole minutes between two points in time, never below zero. Null above six
/// hours: then nobody knows how long the workout was, and no page says it. The
/// clocks of the places don't matter, so summer time and journeys change
/// nothing.
int? minutesBetween(DateTime start, DateTime end) {
  final length = end.difference(start);
  return length > _longest ? null : max(0, length.inMinutes);
}

/// One past workout of a plan, as far as its length matters.
final class PastLength {
  const PastLength({
    required this.length,
    required this.sets,
    required this.planned,
  });

  final Duration length;

  /// Done, without warm-ups.
  final int sets;
  final int planned;

  /// A workout that was left early, or whose clock was changed on the way,
  /// says nothing about a whole one.
  bool get _isTypical =>
      sets > 0 &&
      sets * 2 >= planned &&
      length >= const Duration(minutes: 1) &&
      length <= _longest;
}

/// So many of the newest workouts of a plan are asked.
const pastLengthsAsked = 5;

// Our own choice, for a plan nobody has trained yet.
const _secondsPerRep = 4;
const _secondsPerExercise = 120;
const _usualReps = 10;

/// An exercise of a plan with the goals of its sets.
typedef PlannedGoals = ({PlanExercise row, SetGoals goals});

/// "about 60 min", in steps of five. Null for a plan without exercises.
int? aboutMinutes(
  List<PlannedGoals> exercises, {
  List<PastLength> past = const [],
}) {
  if (exercises.isEmpty) return null;
  final sets = exercises.fold(0, (sum, it) => sum + it.goals.sets);
  final secondsPerSet = [
    for (final it in past)
      if (it._isTypical) it.length.inSeconds / it.sets,
  ]..sort();
  final seconds = secondsPerSet.isEmpty
      ? _planned(exercises)
      : _median(secondsPerSet) * sets;
  return max(1, (seconds / 300).round()) * 5;
}

double _median(List<double> sorted) {
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : (sorted[middle - 1] + sorted[middle]) / 2;
}

/// Lifting, the planned rest after every set but the last, and some time at
/// every exercise for getting it ready and warming up.
double _planned(List<PlannedGoals> exercises) {
  var seconds = 0.0;
  for (final (:row, :goals) in exercises) {
    seconds += _secondsPerExercise;
    for (final goal in goals.each) {
      final lifting =
          goal.seconds ?? (goal.reps ?? _usualReps) * _secondsPerRep;
      seconds += lifting + row.restSeconds;
    }
  }
  return seconds - exercises.last.row.restSeconds;
}
