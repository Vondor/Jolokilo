// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The rules as they were before a set could have a goal of its own (D-059),
/// word for word from 34e0b21, for `same_goals_test.dart`. Not to be changed.
library;

import 'dart:math';

import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';
import 'package:jolokilo/domain/workout/warmups.dart'
    show WarmupOfSet, halfwayPercent, heavyFromPercent;
import 'package:jolokilo/domain/workout/workout_view.dart'
    show LastTime, NumbersFrom;

/// The old answers for one exercise.
({List<bool> warmups, Effort numbers, NumbersFrom from}) oldAnswers(
  WorkoutExercise exercise,
  List<LoggedSet> sets,
  LastTime? lastTime, {
  required bool isFinished,
}) {
  final proposal = _Proposal(exercise, lastTime);
  final (numbers, from) = proposal.next([
    for (final it in sets)
      if (!it.countsAsWarmup) it.done,
  ]);
  return (
    warmups: computeWarmups(
      sets,
      setsLastTime: lastTime?.sets ?? const [],
      expectedGrams: proposal.expectedGrams,
      setsPlanned: exercise.planned?.sets,
      isFinished: isFinished,
    ),
    numbers: numbers,
    from: from,
  );
}

/// For each of [today]'s sets the one of [lastTime] it is compared with, or
/// null. Both lists are in their order, with warm-ups.
///
/// 1. Sets with the same numbers belong together, best those at the same
///    place, whatever counts as a warm-up. So the same workout again is never
///    better, and after one raised set just that one and its old self are left.
/// 2. Every other set that counts is compared with the one of closest weight
///    among those left that counted. A warm-up only if it had the same place
///    and today is at least as heavy: a light day has nothing to do with the
///    warm-ups of a heavy one.
/// 3. What is left are today's warm-ups. Each is compared with a set that
///    counted at the same place, if that is still there.
///
/// Two warm-ups are never compared.
List<LoggedSet?> pairWithLastTime(
  List<LoggedSet> today,
  List<LoggedSet> lastTime,
) {
  final found = <int, LoggedSet>{};
  final left = lastTime.asMap().map(MapEntry.new);
  void pair(int index, int? before) {
    if (before != null) found[index] = left.remove(before)!;
  }

  void pairSame(int index, Iterable<int> places) => pair(
    index,
    places
        .where((it) => left[it]?.done.isSameAs(today[index].done) ?? false)
        .firstOrNull,
  );
  final places = [for (var index = 0; index < today.length; index++) index];
  for (final index in places) {
    pairSame(index, [index]);
  }
  for (final index in places) {
    if (!found.containsKey(index)) pairSame(index, [...left.keys]);
  }

  int weight(LoggedSet set) => set.done.weightGrams ?? 0;
  int heaviest(List<LoggedSet> sets) => sets.map(weight).fold(0, max);
  final isAsHeavy = heaviest(today) >= heaviest(lastTime);
  for (final index in places) {
    final set = today[index];
    if (found.containsKey(index) || set.countsAsWarmup) continue;
    int? closest;
    int distance(int place) => (weight(left[place]!) - weight(set)).abs();
    for (final MapEntry(key: place, value: before) in left.entries) {
      if (before.countsAsWarmup && !(isAsHeavy && place == index)) continue;
      if (closest == null || distance(place) < distance(closest)) {
        closest = place;
      }
    }
    pair(index, closest);
  }
  for (final index in places) {
    if (found.containsKey(index) || !today[index].countsAsWarmup) continue;
    if (left.containsKey(index)) pair(index, index);
  }
  return [
    for (final index in places)
      if (today[index].countsAsWarmup && (found[index]?.countsAsWarmup ?? true))
        null
      else
        found[index],
  ];
}

/// Which of [sets], all of one exercise in one workout and in their order, the
/// app takes for warm-ups. The rules in words are in `docs/WORKOUT_RULES.md`.
///
/// [setsLastTime] are those that counted then, [expectedGrams] is the weight
/// the user is probably working up to, [setsPlanned] comes from the plan.
List<bool> computeWarmups(
  List<LoggedSet> sets, {
  List<LoggedSet> setsLastTime = const [],
  int? expectedGrams,
  int? setsPlanned,
  bool isFinished = false,
}) {
  final day = _Day([
    for (final it in sets)
      if (it.warmupByUser != true) ?it.done.weightGrams,
  ], setsPlanned);
  final heavyFrom = _heavyFrom(day.heaviest, setsLastTime);
  final int warmupsUntil;
  if (expectedGrams != null &&
      day.weights.isNotEmpty &&
      day.heaviest < _heavyFrom(expectedGrams, setsLastTime) &&
      sets.every((it) => it.warmupByUser != false) &&
      !day.isLight(expectedGrams, isFinished: isFinished)) {
    // Still warming up, or stopped while doing so.
    return [for (final it in sets) it.done.weightGrams != null];
  } else if (isFinished && day.isRising) {
    warmupsUntil = 0;
  } else {
    warmupsUntil = sets.indexWhere(
      (it) =>
          it.warmupByUser != true && (it.done.weightGrams ?? 0) >= heavyFrom,
    );
  }
  return [
    for (final (index, it) in sets.indexed)
      it.done.weightGrams != null &&
          index < warmupsUntil &&
          it.done.weightGrams! < heavyFrom,
  ];
}

/// The weight that counts as heavy when the heaviest set has [heaviest] grams:
/// a share of it, or the first set that counted last time if that was lighter
/// and the weights are still similar.
double _heavyFrom(int heaviest, List<LoggedSet> setsLastTime) {
  final share = heaviest * heavyFromPercent / 100;
  final before = [for (final it in setsLastTime) it.done.weightGrams ?? 0];
  return before.isEmpty || before.reduce(max) < share
      ? share
      : min(share, before.first.toDouble());
}

/// The weights of a day without those the user called warm-ups.
final class _Day {
  _Day(this.weights, this.setsPlanned) : heaviest = weights.fold(0, max);
  final List<int> weights;
  final int? setsPlanned;
  final int heaviest;

  /// Three or more sets, exactly as many as planned, each heavier than the one
  /// before and none less than half of the last: 60, 70, 80.
  bool get isRising {
    if (weights.length < 3 || weights.length != setsPlanned) return false;
    for (var i = 1; i < weights.length; i++) {
      if (weights[i] <= weights[i - 1]) return false;
    }
    return weights.first >= heaviest * halfwayPercent / 100;
  }

  /// Whether the user, below heavy for [expectedGrams], isn't on the way up to
  /// it. Once it is over, one set from halfway on is enough: better a warm-up
  /// that counts than a light workout that doesn't.
  bool isLight(int expectedGrams, {required bool isFinished}) {
    final halfway = expectedGrams * halfwayPercent / 100;
    if (weights.where((it) => it >= halfway).length >= (isFinished ? 1 : 3)) {
      return true;
    }
    var notHeavier = 1;
    for (var i = 1; i < weights.length; i++) {
      notHeavier = weights[i] > weights[i - 1] ? 1 : notHeavier + 1;
      if (notHeavier >= (weights[i] >= halfway ? 2 : 3)) return true;
    }
    return false;
  }
}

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
