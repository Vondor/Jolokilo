// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../exercises/known_exercise.dart';
import '../model/choices.dart';
import '../model/day.dart';
import '../model/moment.dart';
import '../model/records.dart';
import '../plans/plan_content.dart';
import '../workout/warmups.dart';
import 'muscle_balance.dart';
import 'planned_sets.dart';
import 'set_count.dart';

/// A workout with what is needed to count it.
final class TrainedWorkout {
  const TrainedWorkout(this.workout, this.exercises);

  final Workout workout;
  final List<TrainedExercise> exercises;
}

final class TrainedExercise {
  const TrainedExercise(
    this.exercise, {
    required this.muscles,
    required this.sets,
    required this.known,
  });

  final WorkoutExercise exercise;

  /// The copies in the workout.
  final List<MuscleUse> muscles;

  /// May hold warm-ups and sets in the bin; they are not counted.
  final List<LoggedSet> sets;

  /// The exercise as it is now, only for its name and whether its muscles were
  /// checked. Null if it was erased for good.
  final KnownExercise? known;

  Map<TrainedMuscle, MuscleRole> get roles => {
    for (final use in muscles) use.muscle: use.role,
  };

  int get setsThatCount =>
      sets.where((it) => it.deletion == null && !it.countsAsWarmup).length;

  /// Whether the copied muscles were never compared with studies. The copy may
  /// be older than the check of the exercise; then it has other muscles than
  /// the exercise has now. An own exercise has the muscles its user chose.
  bool get isNotChecked {
    final known = this.known;
    if (known == null || known.isOwn) return false;
    final copied = roles;
    return known.checkState == CheckState.notChecked ||
        copied.length != known.muscles.length ||
        copied.entries.any((it) => known.muscles[it.key] != it.value);
  }
}

/// The time that "really trained" looks at. It ends with today.
enum TrainedPeriod {
  sevenDays(1),
  fourteenDays(2);

  const TrainedPeriod(this.weeks);
  final int weeks;

  int get days => weeks * 7;

  SetCount _perWeek(int halves) => switch (this) {
    sevenDays => SetCount.halves(halves),
    fourteenDays => SetCount.halvesInTwoWeeks(halves),
  };
}

/// How many weeks the page of one muscle shows.
const weeksShown = 8;

/// The first day that [weeks] weeks up to today need, as `2026-12-29`. Older
/// workouts need not be read.
String firstDayOf(Moment now, {int weeks = weeksShown}) =>
    _daysBefore(now.day, weeks * 7 - 1);

/// The sets really done, whichever plan or folder they came from. The order of
/// [workouts] doesn't matter.
MuscleBalance trainedBalance(
  Iterable<TrainedWorkout> workouts, {
  required TrainedPeriod period,
  required Moment now,
}) {
  final counter = BalanceCounter(period._perWeek);
  for (final it in _inTime(workouts, now, days: period.days)) {
    _count(it, counter);
  }
  return counter.result;
}

/// Seven days in a row and what a muscle got in them.
final class MuscleWeek {
  const MuscleWeek({
    required this.firstDay,
    required this.lastDay,
    required this.sets,
  });

  /// As `2026-12-29`, both included.
  final String firstDay;
  final String lastDay;
  final SetCount sets;
}

/// The last weeks of one muscle, the oldest first. The last one ends today, so
/// it is the same number as the last seven days of [trainedBalance].
List<MuscleWeek> weeksOfMuscle(
  TrainedMuscle muscle,
  Iterable<TrainedWorkout> workouts, {
  required Moment now,
  int weeks = weeksShown,
}) {
  if (!muscle.isCounted) {
    throw ArgumentError.value(muscle, 'muscle', 'is not counted');
  }
  final counters = [
    for (var i = 0; i < weeks; i++) BalanceCounter(SetCount.halves),
  ];
  for (final it in _inTime(workouts, now, days: weeks * 7)) {
    _count(it, counters[_age(it.workout, now)! ~/ 7]);
  }
  return [
    for (var ago = weeks - 1; ago >= 0; ago--)
      MuscleWeek(
        firstDay: _daysBefore(now.day, ago * 7 + 6),
        lastDay: _daysBefore(now.day, ago * 7),
        sets: counters[ago].result.muscles[muscle]!.perWeek,
      ),
  ];
}

/// How often a plan was done, beside how often the user wants to do it.
final class PlanTimes {
  const PlanTimes(this.plan, {required this.done, required this.wanted});

  final Plan plan;

  /// Workouts with at least one set that counts.
  final int done;

  /// In the whole time looked at.
  final int wanted;

  bool get isLessThanWanted => done < wanted;
}

/// For "Pull and Legs only once this week": the plans of [folder] in the order
/// of [plans]. A plan without exercises can't be done, so it is left out.
List<PlanTimes> timesOfPlans(
  Folder folder,
  Iterable<PlanContent> plans,
  Iterable<TrainedWorkout> workouts, {
  required TrainedPeriod period,
  required Moment now,
}) {
  final done = <String, int>{};
  for (final it in _inTime(workouts, now, days: period.days)) {
    final planId = it.workout.planId;
    if (planId != null && it.exercises.any((it) => it.setsThatCount > 0)) {
      done[planId] = (done[planId] ?? 0) + 1;
    }
  }
  return [
    for (final PlanContent(:plan, :exercises) in plansThatCount(folder, plans))
      if (exercises.isNotEmpty)
        PlanTimes(
          plan,
          done: done[plan.id] ?? 0,
          wanted: plan.timesPerWeek * period.weeks,
        ),
  ];
}

void _count(TrainedWorkout it, BalanceCounter counter) {
  for (final trained in it.exercises) {
    counter.add(
      CountedExercise(
        exerciseId: trained.exercise.exerciseId,
        known: trained.known,
        copiedName: trained.exercise.exerciseName,
      ),
      muscles: trained.roles,
      sets: trained.setsThatCount,
      occasion: it.workout.id,
      isNotChecked: trained.isNotChecked,
    );
  }
}

/// Those of the last [days] days that are not in the bin, the newest first, so
/// that the newest name of an exercise is the one that is shown.
List<TrainedWorkout> _inTime(
  Iterable<TrainedWorkout> workouts,
  Moment now, {
  required int days,
}) =>
    [
      for (final it in workouts)
        if (it.workout.deletion == null)
          if (_age(it.workout, now) case final age? when age < days) it,
    ]..sort((a, b) {
      final byTime = b.workout.started.utc.compareTo(a.workout.started.utc);
      return byTime != 0 ? byTime : a.workout.id.compareTo(b.workout.id);
    });

/// How many days ago the workout was: 0 for today. After a long flight to the
/// west the day of a workout can be a later one than today; it was today then.
/// Null if it has not happened yet, because a clock was wrong.
int? _age(Workout workout, Moment now) {
  final days = daysSince(workout.started.day, today: now.day);
  if (days >= 0) return days;
  return workout.started.utc.isAfter(now.utc) ? null : 0;
}

String _daysBefore(String day, int days) =>
    DateTime.parse('${day}T12:00:00Z')
        .subtract(Duration(days: days))
        .toIso8601String()
        .split('T')[0];
