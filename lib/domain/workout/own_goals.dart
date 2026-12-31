// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The rules for an exercise whose planned sets differ, such as 40, 50 and
/// 60 kg (D-059). In words: `docs/WORKOUT_RULES.md`, "A goal for each set".
/// Nothing here is used as long as all sets have the same goal.
library;

import 'dart:math';

import '../model/records.dart';
import '../plans/set_goals.dart';
import 'effort_rules.dart';
import 'warmups.dart';

/// Which set of the plan each of [done] was, from 1: those without warm-ups,
/// in their order. They count from the first one, except if fewer than planned
/// were done and their weights are exactly those of other places: 50 and 60
/// are the second and third of 40, 50, 60.
List<int> placesOf(List<Effort> done, SetGoals goals) {
  final inOrder = [for (var place = 1; place <= done.length; place++) place];
  if (done.length >= goals.sets) return inOrder;
  bool fits(int index, int place) =>
      done[index].weightGrams != null &&
      done[index].weightGrams == goals.of(place).weightGrams;
  final others = <int>[];
  for (var place = 1; place <= goals.sets; place++) {
    if (others.length < done.length && fits(others.length, place)) {
      others.add(place);
    }
  }
  if (others.length < done.length) return inOrder;
  // Whoever has got stronger by one step does 50 × 12 and 60 × 10 now. That
  // the repetitions say.
  int apart(List<int> places) {
    var sum = 0;
    for (final (index, place) in places.indexed) {
      sum += ((done[index].reps ?? 0) - (goals.of(place).reps ?? 0)).abs();
    }
    return sum;
  }

  return apart(others) <= apart(inOrder) ? others : inOrder;
}

/// The same as [placesOf] if there is no doubt about it: the whole plan was
/// done, or exactly the weights of these places. Null if it is a guess.
List<int>? surePlacesOf(List<Effort> done, SetGoals goals) {
  final places = placesOf(done, goals);
  if (done.length >= goals.sets) return places;
  for (final (index, place) in places.indexed) {
    if (done[index].weightGrams != goals.of(place).weightGrams) return null;
  }
  return places;
}

/// What the plan and last time say about each set.
final class OwnGoals {
  OwnGoals(
    this.goals, {
    required List<Effort> lastTime,
    required this.isPlanFirst,
  }) : _lastTime = lastTime,
       _byPlace = Map.fromIterables(placesOf(lastTime, goals), lastTime);

  /// As the exercise can have them.
  final SetGoals goals;

  /// Whether the plan goes before last time, because it was changed since or
  /// because last time was with another plan.
  final bool isPlanFirst;
  final List<Effort> _lastTime;
  final Map<int, Effort> _byPlace;

  /// What was done last time in the set with this place.
  Effort? doneLastTimeAt(int place) => _byPlace[place];

  /// The same for the numbers to offer: a set beyond the plan
  /// and beyond last time is like the last one then, unless that workout ended
  /// early.
  Effort? lastTimeAt(int place) =>
      _byPlace[place] ??
      (place > goals.sets && _lastTime.length >= goals.sets
          ? _lastTime.last
          : null);

  /// What to offer for the set with this place, whatever the user did today,
  /// and whether that is what was done last time. A number that nobody knows
  /// is null.
  (Effort, {bool isLastTime}) at(int place) {
    final before = lastTimeAt(place);
    if (before != null && !isPlanFirst) return (before, isLastTime: true);
    // A goal without a weight says nothing about it.
    return (
      _filled(goals.of(place), before ?? _lastTime.lastOrNull),
      isLastTime: false,
    );
  }

  /// What to offer after [today]'s sets, warm-ups left out, and whether that
  /// comes from a set of today.
  (Effort, {bool isLastTime, bool isToday}) next(List<Effort> today) {
    final (:change, :beyond) = _changeOfWeight(today);
    final (offered, :isLastTime) = at(today.length + 1);
    final whole = _filled(offered, today.lastOrNull);
    final weight = whole.weightGrams;
    final changed = weight == null
        ? null
        : change <= 0
        ? weight + change
        // Never more than the goal, last time and today give reason for.
        : min(weight + change, _mostAt(today.length + 1, weight) + beyond);
    if (changed == null || changed == weight || changed <= 0) {
      return (whole, isLastTime: isLastTime, isToday: !offered.isSameAs(whole));
    }
    return (
      Effort(weightGrams: changed, reps: whole.reps, seconds: whole.seconds),
      isLastTime: false,
      isToday: true,
    );
  }

  /// The heavier one of the goal of this place and what is [offered] for it.
  int _mostAt(int place, int offered) => place > goals.sets
      ? offered
      : max(offered, goals.of(place).weightGrams ?? offered);

  /// By how many grams the user trains heavier or lighter today than was
  /// offered, and by how many of them it is more than the goal and last time.
  /// The newest change counts.
  ({int change, int beyond}) _changeOfWeight(List<Effort> today) {
    var change = 0;
    var beyond = 0;
    for (final (index, done) in today.indexed) {
      final weight = done.weightGrams;
      final offered = at(index + 1).$1.weightGrams;
      if (weight == null || offered == null) continue;
      if (weight == offered + change) continue;
      if (_isAnotherSet(done, index + 1, change)) continue;
      change = weight - offered;
      beyond = max(0, weight - _mostAt(index + 1, offered));
    }
    return (change: change, beyond: beyond);
  }

  /// Whether [done] is rather another set of the plan than a changed one: the
  /// weight is closer to that one's, and the repetitions are not just those of
  /// this place. Then the user only changed the order. A set has the weight
  /// that was offered, with today's change or without it, and that of its goal.
  bool _isAnotherSet(Effort done, int place, int change) {
    Iterable<(int far, int? reps)> numbersOf(int place) sync* {
      final (offered, isLastTime: _) = at(place);
      final goal = goals.of(place);
      if (offered.weightGrams case final weight?) {
        yield ((done.weightGrams! - weight - change).abs(), offered.reps);
        yield ((done.weightGrams! - weight).abs(), offered.reps);
      }
      if (goal.weightGrams case final weight? when place <= goals.sets) {
        yield ((done.weightGrams! - weight).abs(), goal.reps);
      }
    }

    final own = at(place).$1;
    final ownDistance = numbersOf(place).map((it) => it.$1).reduce(min);
    var closest = ownDistance;
    var hasItsReps = false;
    for (var other = 1; other <= goals.sets; other++) {
      if (other == place) continue;
      for (final (far, reps) in numbersOf(other)) {
        if (far < closest) {
          closest = far;
          hasItsReps = false;
        }
        if (far == closest) hasItsReps |= done.reps == reps;
      }
    }
    return closest < ownDistance && (hasItsReps || done.reps != own.reps);
  }

  static Effort _filled(Effort some, Effort? from) => Effort(
    weightGrams: some.weightGrams ?? from?.weightGrams,
    reps: some.reps ?? from?.reps,
    seconds: some.seconds ?? from?.seconds,
  );

  // Warm-ups

  /// Which of [sets] the app takes for warm-ups, as `computeWarmups` does if
  /// all sets have the same goal.
  ///
  /// The sets stand beside their goals in their order. Those before are
  /// warm-ups if the others fit better without them. Every one of them has to
  /// be lighter than the first planned set.
  List<bool> warmupsAmong(List<LoggedSet> sets, {required bool isFinished}) {
    final counting = [...sets.where((it) => it.warmupByUser != true)];
    final done = [for (final it in counting) it.done];
    final first = _lightest(1);
    var warmups = 0;
    if (first != null &&
        done.isNotEmpty &&
        done.every((it) => it.weightGrams != null)) {
      final weights = [for (final it in done) it.weightGrams!];
      final most = counting.indexWhere(
        (it) => it.warmupByUser == false || it.done.weightGrams! >= first,
      );
      final upTo = most < 0 ? done.length : most;
      // Half of the lightest set of a pyramid is often just the empty bar, so
      // here a set has to be above that to say anything.
      final expected = first + 2;
      final halfway = expected * halfwayPercent / 100;
      final isShort = [for (final it in done) _hasFewReps(it, first)];
      if (upTo == done.length &&
          (isFinished
              ? weights.every((it) => it < _heavy(first))
              : weights.indexed.every(
                  (it) => it.$2 < _heavy(first) || isShort[it.$1],
                )) &&
          !isLightDay(
            [
              for (final (index, it) in weights.indexed)
                if (isFinished || !isShort[index]) it,
            ],
            expected,
            isFinished: isFinished,
          )) {
        // Still warming up, or stopped while doing so.
        warmups = done.length;
      } else if (weights.every((it) => it < _heavy(first))) {
        // A light day.
        final from = weights.indexWhere((it) => it >= halfway);
        warmups = from < 0 || from > upTo ? 0 : from;
      } else {
        warmups = _bestFit(weights, upTo, first, isShort);
      }
      // As many as planned: better a warm-up that counts than a light workout
      // that doesn't.
      if (isFinished &&
          done.length == goals.sets &&
          weights.first >= halfway &&
          !_isPlainlyWarmedUp(done, warmups)) {
        warmups = 0;
      }
    }
    final last = warmups == 0 ? null : counting[warmups - 1];
    final until = last == null ? 0 : sets.indexOf(last) + 1;
    return [for (var index = 0; index < sets.length; index++) index < until];
  }

  static double _heavy(int first) => first * heavyFromPercent / 100;

  /// Whether [done] is lighter than the [first] planned set and has so few
  /// repetitions that it only prepares for it. Whatever does as much as any set
  /// of the plan or of last time is none of these.
  bool _hasFewReps(Effort done, int first) {
    final expected = [goals.of(1), if (!isPlanFirst) ?lastTimeAt(1)];
    final reps = expected.map((it) => it.reps).nonNulls;
    if (done.weightGrams! >= first || done.reps == null || reps.isEmpty) {
      return false;
    }
    bool reaches(Effort it) =>
        it.weightGrams != null &&
        done.weightGrams! >= it.weightGrams! &&
        done.reps! >= (it.reps ?? 0);
    return done.reps! * 100 <= reps.reduce(min) * fewRepsPercent &&
        ![
          for (var place = 1; place <= goals.sets; place++) goals.of(place),
          if (!isPlanFirst) ..._lastTime,
        ].any(reaches);
  }

  /// How many sets before the first planned one leave the others closest to
  /// their goals; the fewest of those that are equally good. A set that is
  /// almost as heavy as the first planned one costs something to leave out,
  /// unless it [isShort].
  int _bestFit(List<int> weights, int upTo, int first, List<bool> isShort) {
    var best = 0;
    double? least;
    var leftOut = 0.0;
    for (var warmups = 0; warmups <= upTo; warmups++) {
      if (warmups == weights.length) break;
      if (warmups > 0 &&
          weights[warmups - 1] >= _heavy(first) &&
          !isShort[warmups - 1]) {
        leftOut += first - _heavy(first);
      }
      var apart = leftOut;
      for (var index = warmups; index < weights.length; index++) {
        apart +=
            _known(index - warmups + 1).fold<int?>(null, (least, it) {
              final far = (weights[index] - it).abs();
              return least == null || far < least ? far : least;
            }) ??
            0;
      }
      if (least == null || apart < least) {
        least = apart;
        best = warmups;
      }
    }
    return best;
  }

  /// Whether the sets after [warmups] show by themselves that something is
  /// missing at the end: they are exactly the first ones of the plan, or have
  /// their repetitions and not those of the place they would have otherwise.
  bool _isPlainlyWarmedUp(List<Effort> done, int warmups) {
    if (warmups == 0 || warmups == done.length) return false;
    bool all(bool Function(Effort done, Effort offered) test, int leftOut) => [
      for (var index = warmups; index < done.length; index++)
        [
          goals.of(index - leftOut + 1),
          ?lastTimeAt(index - leftOut + 1),
        ].any((it) => test(done[index], it)),
    ].every((it) => it);
    bool sameReps(Effort a, Effort b) => a.reps == b.reps;
    return all((a, b) => a.isSameAs(b), warmups) ||
        all(sameReps, warmups) && !all(sameReps, 0);
  }

  /// The weights that belong to the set with this place: its goal, and what
  /// was done last time unless the plan has been changed since.
  List<int> _known(int place) => [
    ?goals.of(place).weightGrams,
    if (!isPlanFirst) ?lastTimeAt(place)?.weightGrams,
  ];

  int? _lightest(int place) => _known(
    place,
  ).fold<int?>(null, (least, it) => least == null || it < least ? it : least);
}
