// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// "Maybe too much": when the app may say that a muscle could need a break, and
/// the lighter week the user can try then. In words: `docs/MUSCLE_RULES.md`.
library;

import '../exercises/known_exercise.dart';
import '../model/choices.dart';
import '../model/day.dart';
import '../model/moment.dart';
import '../model/records.dart';
import '../muscles/set_count.dart';
import '../muscles/set_limits.dart';
import '../muscles/trained_sets.dart';
import '../plans/plan_content.dart';
import 'questions.dart';
import 'trend.dart';

/// So many weeks up to today have to be "a lot" on average, and the last one by
/// itself, too. Then one full week does not decide, and whoever has slowed down
/// already is not told to.
const weeksForTooMuch = 4;

/// Stored as the question of a [ProgressAnswer] about a muscle.
const tooMuchQuestion = 'maybe_too_much';

/// Stored as its answers, beside [answerFine]. The second is a lighter week that
/// the user ended early.
const answerLighterWeek = 'lighter_week';
const answerLighterWeekEnded = 'lighter_week_ended';

/// Today is the first.
const lighterWeekDays = 7;

/// How long the hint about the same muscle rests.
int restingAfter(String answer) => answer == answerFine ? longDays : recentDays;

final class TooMuch {
  const TooMuch({
    required this.muscle,
    required this.sets,
    required this.exercise,
    required this.weeks,
  });

  final TrainedMuscle muscle;

  /// In the last 7 days.
  final SetCount sets;

  /// The one that fell most of those with [muscle] as main muscle.
  final KnownExercise exercise;

  /// Over how many weeks its numbers went down.
  final int weeks;
}

/// The muscles that get more than the user's own limit. [workouts] are those of
/// the last [weeksForTooMuch] weeks.
List<TrainedMuscle> musclesOverLimit(
  Iterable<TrainedWorkout> workouts,
  MuscleLimits limits, {
  required Moment now,
}) {
  final lastWeek = trainedBalance(
    workouts,
    period: TrainedPeriod.sevenDays,
    now: now,
  );
  return [
    for (final muscle in lastWeek.withLevel(MuscleLevel.lot, limits))
      if (weeksOfMuscle(
            muscle,
            workouts,
            now: now,
            weeks: weeksForTooMuch,
          ).fold(0, (sum, it) => sum + it.sets.hundredths) >
          limits.of(muscle).enoughUpTo * 100 * weeksForTooMuch)
        muscle,
  ];
}

/// The one hint the app may show, or null. [trends] are those of the exercises
/// done lately; [isCareful] says where something hurts; [tested] are the
/// exercises with a test that runs; [answers] are all that were given, about
/// whatever.
TooMuch? maybeTooMuch(
  Iterable<TrainedWorkout> workouts,
  MuscleLimits limits, {
  required Map<String, Trend> trends,
  required bool Function(KnownExercise exercise) isCareful,
  required Iterable<KnownExercise> tested,
  required Iterable<ProgressAnswer> answers,
  required Moment now,
}) {
  final given = _given(answers, now);
  TooMuch? found;
  var most = 0.0;
  for (final muscle in musclesOverLimit(workouts, limits, now: now)) {
    if (!_mayHint(muscle, given, now)) continue;
    // The app does not suggest fewer sets while it finds out what a change does,
    // least of all if that change was one more set.
    if (tested.any((it) => _trains(it, muscle))) continue;
    final exercises = _mainExercises(muscle, workouts, now);
    // Pain has its own page, and that is more careful than a lighter week.
    if (exercises.any(isCareful)) continue;
    final falling = <(KnownExercise, Trend)>[];
    var isRising = false;
    for (final it in exercises) {
      final trend = trends[it.id];
      if (trend?.state == TrendState.rising) isRising = true;
      if (trend?.state == TrendState.falling) falling.add((it, trend!));
    }
    if (isRising) continue;
    for (final (exercise, trend) in falling) {
      if (trend.percent >= most) continue;
      most = trend.percent;
      found = TooMuch(
        muscle: muscle,
        sets: weeksOfMuscle(muscle, workouts, now: now, weeks: 1).single.sets,
        exercise: exercise,
        weeks: (trend.days / 7).round(),
      );
    }
  }
  return found;
}

/// A lighter week the user has begun.
final class LighterWeek {
  const LighterWeek(this.answerId, this.muscle, this.lastDay);

  final String answerId;
  final TrainedMuscle muscle;
  final String lastDay;
}

/// The one that is on today, or null.
LighterWeek? lighterWeekNow(
  Iterable<ProgressAnswer> answers, {
  required Moment now,
}) {
  final newest = newestAnswer(_given(answers, now));
  if (newest == null || newest.answer != answerLighterWeek) return null;
  final lastDay = dayAfter(newest.asked.day, lighterWeekDays - 1);
  return daysSince(lastDay, today: now.day) > 0
      ? null
      : LighterWeek(newest.id, newest.muscle!, lastDay);
}

/// An exercise of a plan with its sets in a lighter week.
final class LighterExercise {
  const LighterExercise(this.exercise, this.plan, this.sets);

  final KnownExercise exercise;
  final Plan plan;

  /// As the plan has it.
  final int sets;

  /// Half, rounded up, so that nothing is left out.
  int get lighterSets => (sets + 1) ~/ 2;
}

/// What a lighter week for [muscle] means in [plans]. Only exercises with it as
/// main muscle: the others would take training away from other muscles.
List<LighterExercise> lighterWeekIn(
  Iterable<PlanContent> plans,
  TrainedMuscle muscle,
) => [
  for (final PlanContent(:plan, :exercises) in plans)
    if (plan.timesPerWeek > 0)
      for (final PlannedExercise(:planned, :exercise) in exercises)
        if (exercise.muscles[muscle] == MuscleRole.main)
          LighterExercise(exercise, plan, planned.sets),
];

/// Those about this question. One from the future was given while the phone's
/// clock was ahead.
List<ProgressAnswer> _given(Iterable<ProgressAnswer> answers, Moment now) => [
  for (final it in answers)
    if (it.question == tooMuchQuestion &&
        it.muscle != null &&
        !it.asked.utc.isAfter(now.utc))
      it,
];

bool _mayHint(TrainedMuscle muscle, List<ProgressAnswer> given, Moment now) {
  // After any answer the next hint waits, so that they don't come in a row.
  final newest = newestAnswer(given);
  if (newest == null) return true;
  if (daysSince(newest.asked.day, today: now.day) < putOffDays) return false;
  final about = newestAnswer(given.where((it) => it.muscle == muscle));
  if (about == null) return true;
  final again = about.askAgainDay;
  return again != null && daysSince(again, today: now.day) >= 0;
}

/// Whether the sets of [exercise] count for [muscle], if only as halves.
bool _trains(KnownExercise exercise, TrainedMuscle muscle) =>
    switch (exercise.muscles[muscle]) {
      null => false,
      final role => halfSetsFor(role) > 0,
    };

/// Those with sets that count and with [muscle] as main muscle, in these weeks.
Set<KnownExercise> _mainExercises(
  TrainedMuscle muscle,
  Iterable<TrainedWorkout> workouts,
  Moment now,
) {
  final first = firstDayOf(now, weeks: weeksForTooMuch);
  final found = <String, KnownExercise>{};
  for (final TrainedWorkout(:workout, :exercises) in workouts) {
    if (workout.deletion != null ||
        workout.started.utc.isAfter(now.utc) ||
        workout.started.day.compareTo(first) < 0) {
      continue;
    }
    for (final it in exercises) {
      if (it.known case final known?
          when it.setsThatCount > 0 && it.roles[muscle] == MuscleRole.main) {
        found[known.id] = known;
      }
    }
  }
  return found.values.toSet();
}
