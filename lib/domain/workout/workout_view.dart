// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// A workout as the screens, the notification and later the watch show it.
/// Everything here is computed from what is stored; the rules in words are in
/// `docs/WORKOUT_RULES.md`.
library;

import 'dart:math';

import '../model/choices.dart';
import '../model/moment.dart';
import '../model/records.dart';
import '../plans/set_goals.dart';
import 'duration.dart';
import 'effort_rules.dart';
import 'pairs.dart';
import 'times.dart';
import 'warmups.dart';

/// The newest earlier workout of the same plan with this exercise; if there is
/// none, that of any other plan, which then only fills gaps.
final class LastTime {
  LastTime(
    this.workout,
    this.exercise,
    this.allSets, {
    this.isElsewhere = false,
  }) : sets = [...allSets.where((it) => !it.countsAsWarmup)],
       warmups = [...allSets.where((it) => it.countsAsWarmup)];

  final Workout workout;
  final WorkoutExercise exercise;

  /// Done with another plan, so it is not "last time" for this one.
  final bool isElsewhere;

  /// In their order, warm-ups included.
  final List<LoggedSet> allSets;

  /// Without warm-ups. Never empty.
  final List<LoggedSet> sets;
  final List<LoggedSet> warmups;
}

/// Where the numbers for the next set come from, in the order of the rule.
enum NumbersFrom {
  /// The set before, because the user chose another weight today.
  today,

  /// The plan, because its numbers were changed since last time began.
  changedPlan,
  lastTime,
  plan,

  /// Nowhere: the user enters them.
  user,
}

/// The set that comes next. Its place goes back to the service when it is
/// logged, so that button and notification can't store the same set twice.
final class NextSet {
  const NextSet({
    required this.place,
    required this.number,
    required this.numbers,
    required this.from,
    required this.isReady,
  });

  /// Where it is stored. Not for the screen, see [number].
  final int place;

  /// "Set 3", counted without warm-ups.
  final int number;

  /// What "Same again" shows and logs. A part that nobody knows yet is null.
  final Effort numbers;
  final NumbersFrom from;

  /// Whether [numbers] can be logged as they are. If not, there is no "Same
  /// again" and the user enters them.
  final bool isReady;
}

final class SetView {
  const SetView(this.set, {required this.number, required this.lastTime});
  final LoggedSet set;

  /// "Set 3", counted without warm-ups; null for a warm-up.
  final int? number;

  /// The one of last time it is compared with, see [pairWithLastTime].
  final LoggedSet? lastTime;

  bool get isWarmup => number == null;
  SetWord? get word => SetWord.of(set.done.reps);
  bool get isBetter =>
      lastTime != null && set.done.isBetterThan(lastTime!.done);

  /// Only a set that counts on both days can be worse.
  bool get isWorse =>
      !isWarmup &&
      lastTime != null &&
      !lastTime!.countsAsWarmup &&
      lastTime!.done.isBetterThan(set.done);
}

final class ExerciseView {
  const ExerciseView._({
    required this.exercise,
    required this.muscles,
    required this.goals,
    required this.sets,
    required this.lastTime,
    required this.isFirstInPlan,
    required this.next,
  });

  /// [allSets] in their order, with those in the bin. [lastTime] may be from
  /// another plan. [ownGoals] are there only if the planned sets differ.
  factory ExerciseView(
    WorkoutExercise exercise, {
    required List<MuscleUse> muscles,
    required List<LoggedSet> allSets,
    required LastTime? lastTime,
    List<SetGoal> ownGoals = const [],
  }) {
    final sets = [...allSets.where((it) => it.deletion == null)];
    final isElsewhere = lastTime?.isElsewhere ?? false;
    final shown = isElsewhere ? null : lastTime;
    final pairs = pairWithLastTime(sets, shown?.allSets ?? const []);
    var number = 0;
    final views = [
      for (final (index, set) in sets.indexed)
        SetView(
          set,
          number: set.countsAsWarmup ? null : ++number,
          lastTime: pairs[index],
        ),
    ];
    final (numbers, from) = _Proposal(exercise, lastTime).next([
      for (final view in views)
        if (!view.isWarmup) view.set.done,
    ]);
    return ExerciseView._(
      exercise: exercise,
      muscles: muscles,
      goals: switch (exercise.planned) {
        null => null,
        PlannedCopy(:final sets, :final target) => SetGoals.stored(
          sets,
          target,
          ownGoals,
        ),
      },
      sets: views,
      lastTime: shown,
      isFirstInPlan: isElsewhere,
      next: NextSet(
        // Never a place that was used before, also not that of a removed set:
        // so a removed set can always come back to where it was.
        place: allSets.fold(0, (most, it) => max(most, it.position)) + 1,
        number: number + 1,
        numbers: numbers,
        from: from,
        isReady: numbers.isWholeSetOf(exercise.kind),
      ),
    );
  }

  final WorkoutExercise exercise;
  final List<MuscleUse> muscles;

  /// What the plan asked for in each set when the workout started, by the
  /// number of the set without warm-ups. Null for an exercise added during the
  /// workout. [next] does not know them yet.
  final SetGoals? goals;

  /// Today's sets in their order, warm-ups included.
  final List<SetView> sets;

  /// Null the first time, also if it is only the first time in this plan.
  final LastTime? lastTime;

  /// Whether it was done before, but only with other plans.
  final bool isFirstInPlan;
  final NextSet next;

  /// Without warm-ups.
  int get setsDone => sets.where((it) => !it.isWarmup).length;

  /// Null for an exercise added during the workout.
  int? get setsPlanned => exercise.planned?.sets;

  bool get isDone => setsDone >= max(setsPlanned ?? 1, 1);

  /// At least one set better than the one it is compared with, and none worse.
  bool get isBetter =>
      sets.any((it) => it.isBetter) && !sets.any((it) => it.isWorse);

  /// Whether the numbers for the next set are the ones of last time or of a
  /// set of today. What only the plan says, or a workout with another plan, is
  /// not "the same again".
  bool get isSameAgain =>
      lastTime != null && next.from == NumbersFrom.lastTime ||
      sets.any((it) => it.set.done.isSameAs(next.numbers));

  /// The set that shows it: "82.5 kg × 8, last time 80 kg × 8".
  SetView? get betterSet =>
      isBetter ? sets.firstWhere((it) => it.isBetter) : null;
}

final class WorkoutView {
  const WorkoutView({
    required this.workout,
    required this.exercises,
    this.rest,
    this.open,
  });

  final Workout workout;
  final List<ExerciseView> exercises;

  /// The rest after the last set, also when it is over; see `times.dart`.
  final RunningRest? rest;

  /// The exercise the user is at; null in a finished workout.
  final ExerciseView? open;

  /// Without warm-ups.
  int get setsDone => exercises.fold(0, (sum, it) => sum + it.setsDone);

  /// For "6 of 16 sets": sets beyond the plan make this number grow, too.
  int get setsPlanned => exercises.fold(
    0,
    (sum, it) => sum + max(it.setsPlanned ?? 0, it.setsDone),
  );

  /// How many exercises were better than last time.
  int get betterThanLastTime => exercises.where((it) => it.isBetter).length;

  /// What was trained: the muscles of every exercise with a set that counts,
  /// each with its strongest role.
  Map<TrainedMuscle, MuscleRole> get muscles {
    final roles = <TrainedMuscle, MuscleRole>{};
    for (final exercise in exercises.where((it) => it.setsDone > 0)) {
      for (final use in exercise.muscles) {
        final before = roles[use.muscle];
        if (before == null || use.role.index < before.index) {
          roles[use.muscle] = use.role;
        }
      }
    }
    return roles;
  }

  /// Whether nothing at all was logged, not even a warm-up.
  bool get isEmpty => exercises.every((it) => it.sets.isEmpty);

  bool get isDone => exercises.every((it) => it.isDone);

  /// Whole minutes until the end, or until [now] while it runs.
  int? minutes(DateTime now) =>
      minutesBetween(workout.started.utc, workout.ended?.utc ?? now);

  /// The exercise whose set comes after a rest: the open one, or if that is
  /// done the next one. One that isn't in the plan goes on until the user moves
  /// on: nobody else knows how many sets it gets. Null if there is nothing to
  /// rest for.
  ExerciseView? get upNext {
    final open = this.open;
    return open == null || !open.isDone || open.setsPlanned == null
        ? open
        : after(open);
  }

  /// Whether this unfinished workout is one the user forgot: started on another
  /// day, and nothing has happened in it for a while. Nobody means to go on
  /// with it without a word. Training past midnight is no such thing, nor is
  /// one the user chose to go on with today, at [opened].
  bool isLeftBehind(Moment now, {Moment? opened}) {
    final last = [
      workout.started.utc,
      ?opened?.utc,
      for (final it in exercises)
        for (final SetView(:set) in it.sets) set.logged.utc,
      ?rest?.ends,
    ].reduce((a, b) => b.isAfter(a) ? b : a);
    return workout.ended == null &&
        workout.started.day != now.day &&
        opened?.day != now.day &&
        now.utc.difference(last) > leftBehindAfter;
  }

  /// What "Next: ..." offers after [current]: the next exercise with sets
  /// left, and after the last one those that were skipped. Null when all are
  /// done.
  ExerciseView? after(ExerciseView current) {
    final index = exercises.indexWhere(
      (it) => it.exercise.id == current.exercise.id,
    );
    return [
      ...exercises.skip(index + 1),
      ...exercises.take(max(index, 0)),
    ].where((it) => !it.isDone).firstOrNull;
  }
}

/// What the app takes for warm-ups among [sets], those of [exercise] that are
/// not in the bin. The service stores the answer after every change.
List<bool> warmupsOf(
  List<LoggedSet> sets, {
  required WorkoutExercise exercise,
  required LastTime? lastTime,
  required bool isFinished,
}) => computeWarmups(
  sets,
  setsLastTime: lastTime?.sets ?? const [],
  expectedGrams: _Proposal(exercise, lastTime).expectedGrams,
  setsPlanned: exercise.planned?.sets,
  isFinished: isFinished,
);

/// The order behind "Same again".
final class _Proposal {
  _Proposal(WorkoutExercise exercise, this.lastTime)
    : kind = exercise.kind,
      planned = exercise.planned;

  final ExerciseKind kind;
  final PlannedCopy? planned;
  final LastTime? lastTime;

  /// For the set after [today]'s sets, warm-ups left out.
  (Effort, NumbersFrom) next(List<Effort> today) {
    final userChose = today.indexed.any((it) {
      final (expected, _) = without(today: it.$1);
      return !expected.isWholeSetOf(kind) ||
          expected.weightGrams != it.$2.weightGrams;
    });
    return userChose
        ? (today.last, NumbersFrom.today)
        : without(today: today.length);
  }

  /// The target of the plan, if it goes before last time: it was changed since
  /// that workout began, or that was with another plan.
  Effort? get planFirst {
    final changed = planned?.numbersChanged;
    return switch (lastTime) {
      LastTime(isElsewhere: true) => planned?.target.onlyFor(kind),
      LastTime(:final workout)
          when changed != null && changed.isAfter(workout.started.utc) =>
        planned?.target.onlyFor(kind),
      _ => null,
    };
  }

  /// The heaviest weight to expect today. Null without a last time.
  int? get expectedGrams =>
      planFirst?.weightGrams ??
      lastTime?.sets
          .map((it) => it.done.weightGrams)
          .nonNulls
          .fold<int>(0, max);

  /// What the plan and last time say about the set with this [today] index,
  /// whatever the user did today.
  (Effort, NumbersFrom) without({required int today}) {
    final before = lastTime?.sets ?? const [];
    if (before.isEmpty) {
      final target = planned?.target.onlyFor(kind);
      return target == null
          ? (const Effort(), NumbersFrom.user)
          : (target, NumbersFrom.plan);
    }
    // More sets than last time: go on like its last one.
    final same = before[min(today, before.length - 1)].done;
    if (planFirst case final target?) {
      // A plan without a weight says nothing about it.
      return (
        Effort(
          weightGrams: target.weightGrams ?? same.weightGrams,
          reps: target.reps ?? same.reps,
          seconds: target.seconds ?? same.seconds,
        ),
        lastTime!.isElsewhere ? NumbersFrom.plan : NumbersFrom.changedPlan,
      );
    }
    return (same, NumbersFrom.lastTime);
  }
}
