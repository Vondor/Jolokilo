// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Whether somebody gets stronger in an exercise, compared only with
/// themselves. In words, with sources and measured errors:
/// `docs/PROGRESS_RULES.md`.
library;

import 'dart:math';

import '../model/day.dart';
import '../model/moment.dart';
import 'comparable.dart';
import 'judging.dart';
import 'statistics.dart';

/// The two times looked at, in days up to today.
const recentDays = 42;
const longDays = 91;

/// Workouts longer ago change nothing: one more than this tells that the
/// training goes on since before the [longDays], as a longer gap is a break.
const daysThatMatter = longDays + breakDays;

/// A trend needs at least so many workouts ...
const fewestWorkouts = 6;

/// ... from the first to the last one so many days ...
const fewestDays = 21;

/// ... and "no change" nearly the whole time it looks at. Enough is, too, if
/// the training began before that time: whoever trains every ten days has no
/// workout right at its edge.
const daysMissingForFlat = 7;

/// "No change" is said only if a change of this size, in percent of strength,
/// would have been seen.
const flatPercent = 5.0;

/// How long the user has trained with weights. The app does not know it from
/// its data: a new user of the app may have trained for years.
enum Experience { beginner, experienced }

enum TrendState { rising, flat, falling, notEnough }

/// Why nothing can be said.
enum Missing {
  /// Nobody knows whether more means stronger here, for example with help
  /// from a machine or a band. More workouts will not change that.
  direction,

  /// Too few workouts since the start, a break or a fresh start.
  workouts,

  /// None for [breakDays] days.
  recentWorkouts,

  /// Enough workouts, but the first that counts is not long enough ago.
  time,

  /// Enough of both, but the results differ too much for a change so small.
  steadiness,

  /// More weight and fewer repetitions, or the other way round.
  sameWay,

  /// Fewer repetitions or seconds in an exercise that logs no kilos: the user
  /// may have added weight (`loadIsHidden`).
  hiddenLoad,

  /// The numbers fell, but the exercise is now done with another plan or later
  /// in the workout, so before and after are not the same thing.
  changedTraining,
}

final class Trend {
  const Trend._(
    this.state, {
    this.missing,
    this.measure,
    this.line,
    this.percent = 0,
    this.from = const [],
    this.lookedAt = 0,
  });

  final TrendState state;

  /// Null unless [state] is [TrendState.notEnough].
  final Missing? missing;

  /// The number that shows it, and the unit of [line]. Null without a line.
  final Measure? measure;

  /// Ready to be drawn; `day` counts from the first workout of [from].
  final TrendLine? line;

  /// The change along [line], in percent of strength; below zero if weaker.
  final double percent;

  /// The workouts since the start, a break or a fresh start.
  final List<WorkoutValue> from;

  /// How many of [from] are in the last [longDays] days.
  final int lookedAt;

  /// How many days [line] covers, for "no change for 3 months".
  int get days => line == null ? 0 : line!.end.day - line!.start.day;
}

/// The trend up to [now]. [values] come from [valuesOf]; [countFrom] is the
/// day of a fresh start (`countFromDay` in `questions.dart`).
/// [moreIsStronger] comes from `moreMeansStronger`; without it the trend has
/// only the workouts, no line and no statement.
Trend trendOf(
  List<WorkoutValue> values, {
  required Moment now,
  required bool moreIsStronger,
  Experience experience = Experience.experienced,
  String? countFrom,
}) {
  final today = now.day;
  final since = _sinceTheBreak([
    for (final it in values)
      if (countFrom == null || daysSince(it.day, today: countFrom) <= 0) it,
  ]);
  bool isIn(WorkoutValue it, int days) =>
      daysSince(it.day, today: today) < days;
  final lookedAt = since.where((it) => isIn(it, longDays)).length;
  Trend cannotSay(Missing missing) => Trend._(
    TrendState.notEnough,
    missing: missing,
    from: since,
    lookedAt: lookedAt,
  );
  if (!moreIsStronger) return cannotSay(Missing.direction);
  if (since.isEmpty) return cannotSay(Missing.workouts);
  if (daysSince(since.last.day, today: today) >= breakDays) {
    return cannotSay(Missing.recentWorkouts);
  }

  _Look look(int days) => _Look([
    for (final it in since)
      if (isIn(it, days)) it,
  ], since.first.day);
  Trend say(TrendState state, _Look look) {
    final shown = look.shown!;
    return Trend._(
      state,
      measure: shown.measure,
      line: shown.line,
      percent: shown.line.change.amount / shown.onePercent,
      from: since,
      lookedAt: lookedAt,
    );
  }

  final recent = look(recentDays), long = look(longDays);
  // The newest weeks win if they say something. Shown is the longer time if it
  // says the same.
  final direction = recent.direction == Direction.unclear
      ? long.direction
      : recent.direction;
  if (direction == Direction.down && loadIsHidden(since)) {
    return cannotSay(Missing.hiddenLoad);
  }
  if (direction != Direction.unclear) {
    final shown = long.direction == direction ? long : recent;
    if (direction == Direction.down) {
      if (_notAFall(shown) case final missing?) return cannotSay(missing);
    }
    return say(
      direction == Direction.up ? TrendState.rising : TrendState.falling,
      shown,
    );
  }
  if (recent.isOpposed || long.isOpposed) return cannotSay(Missing.sameWay);
  final forFlat = [
    if (experience == Experience.beginner) (recent, recentDays),
    (long, longDays),
  ];
  bool isLongEnough(_Look look, int days) =>
      !isIn(since.first, days) || look.coveredDays >= days - daysMissingForFlat;
  for (final (it, days) in forFlat) {
    if (isLongEnough(it, days) && it.isFlatOver(days - daysMissingForFlat)) {
      return say(TrendState.flat, it);
    }
  }
  if (!long.isEnough) return cannotSay(Missing.workouts);
  return cannotSay(
    isLongEnough(long, forFlat.first.$2) ? Missing.steadiness : Missing.time,
  );
}

/// The second best workout of the newer half must have fallen by at least this part of
/// what the line fell. In an even fall it is about a half.
const _bestMustFall = 1 / 4;

/// Where some workouts can't be compared, the line of the others must fall
/// clearly by itself, or by at least this part of what the line of all fell. The
/// second is enough because they are fewer: without it the real fall of somebody
/// who does another plan now and then would often stay hidden.
const _alikeMustFall = 4 / 5;

/// Why the line of [look] goes down although nobody has to have got weaker, or
/// null. The older half of the workouts is compared with the newer one, and
/// only what is alike in both: a light plan that came in beside a heavy one, or
/// took its place, pulls the line down by itself, and so does a later place in
/// the workout. An earlier place makes nobody weaker, so it is compared.
Missing? _notAFall(_Look look) {
  final (:measure, :line, onePercent: _) = look.shown!;
  final values = having(measure, look.values);
  final half = values.length ~/ 2;
  final plans = {for (final it in values.take(half)) it.planId}
    ..retainAll({for (final it in values.skip(half)) it.planId});
  var before = [
    for (final it in values.take(half))
      if (plans.contains(it.planId)) it,
  ];
  var after = [
    for (final it in values.skip(half))
      if (plans.contains(it.planId)) it,
  ];
  if (before.isEmpty) return Missing.changedTraining;
  final placesBefore = [for (final it in before) ?it.place?.toDouble()];
  final placesAfter = [for (final it in after) ?it.place?.toDouble()];
  if (placesBefore.isNotEmpty &&
      placesAfter.isNotEmpty &&
      medianOf(placesAfter) - medianOf(placesBefore) >= 1) {
    return Missing.changedTraining;
  }
  // Some may still be from before the exercise moved back, or after it.
  bool isAlike(WorkoutValue old, WorkoutValue now) =>
      old.planId == now.planId &&
      (old.place == null || now.place == null || old.place! >= now.place!);
  (before, after) = (
    [
      for (final it in before)
        if (after.any((now) => isAlike(it, now))) it,
    ],
    [
      for (final it in after)
        if (before.any((old) => isAlike(old, it))) it,
    ],
  );
  // Those of a plan that is in one half only were left out above. They count
  // here, too: the line of all goes through them, so it can fall just because
  // a lighter plan took the place of the old one.
  final alike = [...before, ...after];
  if (alike.length < values.length) {
    final same = _Look(alike, look.firstDay);
    final fallsAsMuch = switch (same.shown) {
      (measure: final its, line: final itsLine, onePercent: _) =>
        its == measure &&
            itsLine.change.amount <= line.change.amount * _alikeMustFall,
      null => false,
    };
    if (same.direction != Direction.down && !fallsAsMuch) {
      return Missing.changedTraining;
    }
  }
  // The second best, so that a single workout doesn't decide here either.
  double best(List<WorkoutValue> some) {
    final numbers = [for (final it in some) measure.of(it)!]..sort();
    return numbers[max(0, numbers.length - 2)];
  }

  final fell = best(before) - best(after);
  return fell < -line.change.amount * _bestMustFall ? Missing.steadiness : null;
}

List<WorkoutValue> _sinceTheBreak(List<WorkoutValue> values) {
  for (var i = values.length - 1; i > 0; i--) {
    if (daysSince(values[i - 1].day, today: values[i].day) >= breakDays) {
      return values.sublist(i);
    }
  }
  return values;
}

typedef _Shown = ({Measure measure, TrendLine line, double onePercent});

/// What a stretch of time shows.
final class _Look {
  _Look(this.values, this.firstDay) {
    if (values.isEmpty) return;
    final judged = [
      for (final measure in measuresFor(values)) ?_judge(measure, values),
    ];
    isEnough = judged.isNotEmpty;
    if (!isEnough) return;
    final all = together(
      [for (final it in judged) it.shown.measure],
      values,
      (measure) => _judge(measure, values)!.direction,
    );
    direction = all.direction;
    isOpposed = all.isOpposed;
    _couldBePercent = judged.map((it) => it.couldBePercent).reduce(max);
    shown = judged
        .firstWhere(
          (it) => it.direction == direction,
          orElse: () => judged.first,
        )
        .shown;
  }

  final List<WorkoutValue> values;

  /// Days are counted from here.
  final String firstDay;

  bool isEnough = false;
  Direction direction = Direction.unclear;
  bool isOpposed = false;
  double _couldBePercent = double.infinity;
  _Shown? shown;

  int get coveredDays =>
      shown == null ? 0 : shown!.line.end.day - shown!.line.start.day;

  /// Whether a change of [flatPercent] within [days] days would have been seen.
  /// Dots that cover fewer days have to be steadier for it.
  bool isFlatOver(int days) =>
      isEnough && _couldBePercent * max(1, days / coveredDays) <= flatPercent;

  ({Direction direction, double couldBePercent, _Shown shown})? _judge(
    Measure measure,
    List<WorkoutValue> all,
  ) {
    final values = having(measure, all);
    if (values.length < fewestWorkouts) return null;
    if (daysSince(values.first.day, today: values.last.day) < fewestDays) {
      return null;
    }
    final onePercent = onePercentOf(measure, values);
    final half = values.length ~/ 2;
    final doubt =
        onePercent *
        formulaDoubt(measure, values.take(half), values.skip(half));
    final dots = [
      for (final it in values)
        (day: daysSince(firstDay, today: it.day), value: measure.of(it)!),
    ];
    TrendLine? lineOf(List<Dot> some) => TrendLine.through(
      some,
      smallestScatter: onePercent * smallestScatterPercent,
    );
    final line = lineOf(dots)!;
    return (
      direction: withoutAnyOne(dots, (some) {
        final change = lineOf(some)?.change;
        if (change == null) return Direction.unclear;
        if (change.sureAmount(Sureness.high) > doubt) return Direction.up;
        return change.sureAmount(Sureness.veryHigh) < -doubt
            ? Direction.down
            : Direction.unclear;
      }),
      couldBePercent:
          (line.change.couldBe(Sureness.normal) + doubt) / onePercent,
      shown: (measure: measure, line: line, onePercent: onePercent),
    );
  }
}
