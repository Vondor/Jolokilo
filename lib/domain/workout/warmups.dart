// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import '../model/records.dart';

/// A set is heavy from this share of the day's heaviest set on, in percent.
/// Our own choice, not a study result; one tap of the user corrects it.
const heavyFromPercent = 80;

/// Below this share of the expected weight a set hardly ever counts, in
/// percent: it is the empty bar or the first step up. Our own choice, too.
const halfwayPercent = 50;

/// Up to this share of the planned repetitions a set lighter than planned is a
/// warm-up, in percent. Our own choice, too, and only for sets that differ.
const fewRepsPercent = 50;

extension WarmupOfSet on LoggedSet {
  /// What the user said wins over what the app computed.
  bool get countsAsWarmup => warmupByUser ?? isWarmup;
}

/// Whether somebody who is expected to lift [expectedGrams] and has done only
/// lighter sets of these [weights] isn't on the way up to it.
bool isLightDay(
  List<int> weights,
  int expectedGrams, {
  required bool isFinished,
}) => _Day(weights, null).isLight(expectedGrams, isFinished: isFinished);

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
