// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Which number workouts are compared by, and what a change of it means. Used
/// by the trend and by the result of a test.
library;

import '../model/day.dart';
import 'comparable.dart';
import 'statistics.dart';

/// The scatter the app always assumes, in percent of strength, also if the
/// logged numbers are the same every time.
const smallestScatterPercent = 1.0;

/// So many days without the exercise are a break. What was before it is not
/// compared with what came after.
const breakDays = 21;

/// If the usual repetitions differ by this much, part of a change of the
/// estimated maximum may come from the formula ...
const repsThatMatter = 3;

/// ... and so much of it is not believed, in percent.
const formulaPercent = 5.0;

/// With 0 kg (dips, a plate on a belt later) the own body is the load, and the
/// app does not know it here. So much is assumed instead, only to say how much
/// a plate is in percent. Rather too light, so that a real change is not lost.
const assumedBodyGrams = 60000.0;

enum Direction { up, down, unclear }

/// Whether fewer repetitions or seconds may only mean that weight was added:
/// a plate on the belt for dips, a vest for a plank. Such exercises log no
/// kilos, so a fall is never said for them.
bool loadIsHidden(Iterable<WorkoutValue> values) =>
    values.any((it) => it.best.weightGrams == null);

/// By estimated maximum if at least half of the workouts, and half of the
/// newest six, have one, and none was done with 0 kg. Otherwise by weight and
/// repetitions, or by the one number the exercise has.
List<Measure> measuresFor(List<WorkoutValue> values) {
  final best = values.last.best;
  if (best.seconds != null) return const [Measure.seconds];
  if (best.weightGrams == null) return const [Measure.reps];
  bool isHalf(Iterable<WorkoutValue> some) =>
      2 * some.where((it) => it.estimatedMax != null).length >= some.length;
  final newest = values.skip(values.length > 6 ? values.length - 6 : 0);
  final hasZero = values.any((it) => it.best.weightGrams == 0);
  return !hasZero && isHalf(values) && isHalf(newest)
      ? const [Measure.estimatedMax]
      : const [Measure.weight, Measure.reps];
}

/// Those that have this [measure].
List<WorkoutValue> having(Measure measure, Iterable<WorkoutValue> values) => [
  for (final it in values)
    if (measure.of(it) != null) it,
];

double onePercentOf(Measure measure, Iterable<WorkoutValue> values) {
  final numbers = [for (final it in values) measure.of(it)!];
  final withBody = measure == Measure.weight && numbers.contains(0);
  return measure.onePercentAt(
    medianOf(numbers) + (withBody ? assumedBodyGrams : 0),
  );
}

/// How much of a change is not believed, because the repetitions changed too.
double formulaDoubt(
  Measure measure,
  Iterable<WorkoutValue> before,
  Iterable<WorkoutValue> after,
) {
  if (measure != Measure.estimatedMax && measure != Measure.weightWithReps) {
    return 0;
  }
  double usual(Iterable<WorkoutValue> values) =>
      medianOf([for (final it in values) it.best.reps!.toDouble()]);
  return (usual(before) - usual(after)).abs() >= repsThatMatter
      ? formulaPercent
      : 0;
}

/// The direction only if it stays the same whichever single workout is left
/// out, so that one alone never decides.
Direction withoutAnyOne<T>(
  List<T> all,
  Direction Function(List<T> some) judge,
) {
  final direction = judge(all);
  if (direction == Direction.unclear) return direction;
  for (var i = 0; i < all.length; i++) {
    final others = [...all]..removeAt(i);
    if (judge(others) != direction) return Direction.unclear;
  }
  return direction;
}

/// What the numbers say together, judged one by one with [directionOf]. If the
/// weight goes up and the repetitions down, nobody can say which counts more.
/// And for "stronger" or "weaker" both as one number must say the same.
({Direction direction, bool isOpposed}) together(
  List<Measure> measures,
  List<WorkoutValue> values,
  Direction Function(Measure measure) directionOf,
) {
  final all = measures.map(directionOf).toSet();
  final up = all.contains(Direction.up), down = all.contains(Direction.down);
  if (up == down) {
    return (direction: Direction.unclear, isOpposed: up && down);
  }
  final direction = up ? Direction.up : Direction.down;
  final isDoubted =
      measures.contains(Measure.weight) &&
      having(Measure.weightWithReps, values).length == values.length &&
      directionOf(Measure.weightWithReps) != direction;
  return (
    direction: isDoubted ? Direction.unclear : direction,
    isOpposed: false,
  );
}

/// Whether [values] have a break somewhere, or before [firstDay] or after
/// [lastDay] if those are given.
bool hasBreak(List<WorkoutValue> values, {String? firstDay, String? lastDay}) {
  final days = [?firstDay, for (final it in values) it.day, ?lastDay];
  for (var i = 1; i < days.length; i++) {
    if (daysSince(days[i - 1], today: days[i]) >= breakDays) return true;
  }
  return false;
}
