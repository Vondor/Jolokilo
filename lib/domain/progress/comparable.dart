// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What one workout says about how strong somebody is in one exercise. In
/// words, with the sources: `docs/PROGRESS_RULES.md`.
library;

import '../exercises/results.dart';
import '../model/choices.dart';
import '../model/moment.dart';
import '../model/records.dart';
import '../workout/warmups.dart';

/// Above this number of repetitions no maximum is estimated.
const mostRepsForMax = 10;

/// One exercise in one workout.
final class ExerciseWorkout {
  const ExerciseWorkout(this.workout, {required this.kind, required this.sets});

  final Workout workout;

  /// As copied into the workout.
  final ExerciseKind kind;

  /// Those of every place the exercise has in the workout. May hold warm-ups
  /// and sets in the bin; they are not used.
  final List<LoggedSet> sets;
}

/// The weight that could probably be lifted once, in grams: weight × (1 +
/// repetitions ÷ 30), and for a single repetition the weight itself. Null if
/// the set says too little about it: no weight, or more than
/// [mostRepsForMax] repetitions.
double? estimatedMaxGrams(Effort done) {
  final Effort(weightGrams: weight, :reps) = done;
  if (weight == null || weight <= 0) return null;
  if (reps == null || reps < 1 || reps > mostRepsForMax) return null;
  return reps == 1 ? weight.toDouble() : weight * (30 + reps) / 30;
}

/// The numbers that workouts are compared by.
enum Measure {
  /// In grams.
  estimatedMax,

  /// The weight itself, in grams, looked at together with [reps].
  weight,
  reps,
  seconds,

  /// Weight and repetitions of a long set as one number, in grams, with one
  /// repetition worth a thirtieth of the weight. Never shown, because that is
  /// no good estimate of a maximum. It only stops a wrong "stronger" or
  /// "weaker" when more weight means fewer repetitions.
  weightWithReps;

  double? of(WorkoutValue it) => switch (this) {
    estimatedMax => it.estimatedMax,
    weight => it.best.weightGrams?.toDouble(),
    reps => it.best.reps?.toDouble(),
    seconds => it.best.seconds?.toDouble(),
    weightWithReps => switch (it.best) {
      Effort(weightGrams: final weight?, reps: final reps?) when weight > 0 =>
        weight * (30 + reps) / 30,
      _ => null,
    },
  };

  /// What one percent more strength is in this number, when it is usually
  /// [level]. One repetition is worth a thirtieth of the weight, as in
  /// [estimatedMaxGrams]. Seconds vary more than kilos, so they count a third.
  double onePercentAt(double level) => switch (this) {
    estimatedMax || weight || weightWithReps => level / 100,
    reps => (30 + level) / 100,
    seconds => 3 * level / 100,
  };
}

/// What counts of one workout: one dot in the chart.
final class WorkoutValue {
  const WorkoutValue({
    required this.workoutId,
    required this.started,
    required this.done,
    required this.best,
    required this.estimatedMax,
    this.planId,
    this.place,
  });

  final String workoutId;
  final Moment started;

  /// The plan of the workout, or null for one without a plan.
  final String? planId;

  /// How many other exercises were begun before it in the workout, as really
  /// done and not as planned. Null if that isn't known.
  final int? place;

  /// Every set that counts.
  final List<Effort> done;

  /// The heaviest set; of equally heavy ones the longest.
  final Effort best;

  /// The highest of the workout, in grams. Null if the heaviest set was too
  /// long, or had no weight.
  final double? estimatedMax;

  String get day => started.day;
}

/// The sets of one exercise in one finished workout, already without warm-ups
/// and without the bin: all that is needed of it here.
typedef DoneInWorkout = ({
  String workoutId,
  Moment started,
  ExerciseKind kind,
  List<Effort> done,
  String? planId,
  int? place,
});

/// One value for each workout that counts, the oldest first. Left out are
/// running workouts, those in the bin, those from the future (the clock was
/// wrong), and those from before the exercise got the kind it has now.
List<WorkoutValue> valuesOf(
  Iterable<ExerciseWorkout> workouts, {
  required Moment now,
}) => valuesOfDone([
  for (final ExerciseWorkout(:workout, :kind, :sets) in workouts)
    if (workout.deletion == null && workout.ended != null)
      (
        workoutId: workout.id,
        started: workout.started,
        kind: kind,
        planId: workout.planId,
        place: null,
        done: [
          for (final set in sets)
            if (set.deletion == null && !set.countsAsWarmup) set.done,
        ],
      ),
], now: now);

/// The same as [valuesOf] for what the database has already sorted out.
List<WorkoutValue> valuesOfDone(
  Iterable<DoneInWorkout> workouts, {
  required Moment now,
}) {
  final counting =
      [
        for (final it in workouts)
          if (it.done.isNotEmpty && !it.started.utc.isAfter(now.utc))
            (it.kind, _valueOf(it)),
      ]..sort((a, b) {
        final byTime = a.$2.started.utc.compareTo(b.$2.started.utc);
        return byTime != 0 ? byTime : a.$2.workoutId.compareTo(b.$2.workoutId);
      });
  return [
    for (final (kind, value) in counting)
      if (kind == counting.last.$1) value,
  ];
}

WorkoutValue _valueOf(DoneInWorkout it) {
  final done = it.done;
  final best = done.reduce((a, b) => compareEfforts(a, b) <= 0 ? a : b);
  double? highest;
  if (estimatedMaxGrams(best) != null) {
    for (final max in done.map(estimatedMaxGrams).nonNulls) {
      if (highest == null || max > highest) highest = max;
    }
  }
  return WorkoutValue(
    workoutId: it.workoutId,
    started: it.started,
    done: done,
    best: best,
    estimatedMax: highest,
    planId: it.planId,
    place: it.place,
  );
}
