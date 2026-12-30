// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Whether somebody gets stronger in an exercise, compared only with
/// themselves. In words, with sources and measured errors:
/// `docs/PROGRESS_RULES.md`.
library;

import '../model/day.dart';
import '../model/moment.dart';
import 'comparable.dart';
import 'judging.dart';
import 'statistics.dart';

/// The two times looked at, in days up to today.
const recentDays = 42;
const longDays = 91;

/// A trend needs at least so many workouts ...
const fewestWorkouts = 6;

/// ... from the first to the last one so many days ...
const fewestDays = 21;

/// ... and "no change" nearly the whole time it speaks of.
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

  /// Enough workouts, but not over a long enough time yet.
  time,

  /// The results differ so much that a change would not be seen.
  steadiness,

  /// More weight and fewer repetitions, or the other way round.
  sameWay,

  /// Fewer repetitions or seconds in an exercise that logs no kilos: the user
  /// may have added weight (`loadIsHidden`).
  hiddenLoad,
}

final class Trend {
  const Trend._(
    this.state, {
    this.missing,
    this.measure,
    this.line,
    this.percent = 0,
    this.from = const [],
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
  Trend cannotSay(Missing missing) =>
      Trend._(TrendState.notEnough, missing: missing, from: since);
  if (!moreIsStronger) return cannotSay(Missing.direction);
  if (since.isEmpty) return cannotSay(Missing.workouts);
  if (daysSince(since.last.day, today: today) >= breakDays) {
    return cannotSay(Missing.recentWorkouts);
  }

  _Look look(int days) => _Look([
    for (final it in since)
      if (daysSince(it.day, today: today) < days) it,
  ], since.first.day);
  Trend say(TrendState state, _Look look) {
    final shown = look.shown!;
    return Trend._(
      state,
      measure: shown.measure,
      line: shown.line,
      percent: shown.line.change.amount / shown.onePercent,
      from: since,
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
    return say(
      direction == Direction.up ? TrendState.rising : TrendState.falling,
      long.direction == direction ? long : recent,
    );
  }
  if (recent.isOpposed || long.isOpposed) return cannotSay(Missing.sameWay);
  final forFlat = [
    if (experience == Experience.beginner) (recent, recentDays),
    (long, longDays),
  ];
  for (final (it, days) in forFlat) {
    if (it.isFlat && it.coveredDays >= days - daysMissingForFlat) {
      return say(TrendState.flat, it);
    }
  }
  if (!long.isEnough) return cannotSay(Missing.workouts);
  final daysNeeded = forFlat.first.$2 - daysMissingForFlat;
  return cannotSay(
    long.coveredDays < daysNeeded ? Missing.time : Missing.steadiness,
  );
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
  _Look(List<WorkoutValue> values, this.firstDay) {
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
    isFlat = judged.every((it) => it.isFlat);
    shown = judged
        .firstWhere(
          (it) => it.direction == direction,
          orElse: () => judged.first,
        )
        .shown;
  }

  /// Days are counted from here.
  final String firstDay;

  bool isEnough = false;
  Direction direction = Direction.unclear;
  bool isOpposed = false;
  bool isFlat = false;
  _Shown? shown;

  int get coveredDays =>
      shown == null ? 0 : shown!.line.end.day - shown!.line.start.day;

  ({Direction direction, bool isFlat, _Shown shown})? _judge(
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
      isFlat:
          line.change.couldBe(Sureness.normal) + doubt <=
          onePercent * flatPercent,
      shown: (measure: measure, line: line, onePercent: onePercent),
    );
  }
}
