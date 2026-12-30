// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Before and after a change that was tried for eight weeks. In words:
/// `docs/PROGRESS_RULES.md`.
library;

import '../model/choices.dart';
import '../model/day.dart';
import 'comparable.dart';
import 'judging.dart';
import 'statistics.dart';

const testDays = 56;

/// "Now" are the last days of the test, because the first ones belong to
/// getting used to it.
const nowDays = 28;

const fewestWorkoutsBefore = 6;
const fewestWorkoutsNow = 4;

enum TestOutcome implements Stored {
  better('better'),
  worse('worse'),
  cannotTell('cannot_tell');

  const TestOutcome(this.stored);
  @override
  final String stored;
}

final class TestResult {
  const TestResult._(this.outcome, {this.measure, this.before, this.now});

  final TestOutcome outcome;

  /// The unit of [before] and [now]; all three are null if there were too few
  /// workouts, a break, no number to compare, or if nobody knows whether more
  /// means stronger.
  final Measure? measure;
  final double? before;
  final double? now;
}

/// The planned last day of a test that starts on [startDay].
String endOfTest(String startDay) => _daysAfter(startDay, testDays);

/// Compares the eight weeks before [startDay] with the last four weeks up to
/// [endsDay]. The workout on [startDay] still counts as before, because the
/// question comes after it. Later workouts change nothing.
///
/// Without [moreIsStronger] (`moreMeansStronger`) nothing can be told.
///
/// "Better" means better than before, not that the change was the reason.
TestResult resultOfTest(
  List<WorkoutValue> values, {
  required String startDay,
  required String endsDay,
  required bool moreIsStronger,
}) {
  const nothing = TestResult._(TestOutcome.cannotTell);
  if (!moreIsStronger) return nothing;
  List<WorkoutValue> between(String after, String until) => [
    for (final it in values)
      if (daysSince(after, today: it.day) > 0 &&
          daysSince(it.day, today: until) >= 0)
        it,
  ];
  final before = between(_daysAfter(startDay, -testDays), startDay);
  final during = between(startDay, endsDay);
  final now = between(_daysAfter(endsDay, -nowDays), endsDay);
  if (before.isEmpty ||
      now.isEmpty ||
      hasBreak([...before, ...during], lastDay: endsDay)) {
    return nothing;
  }
  // The same number must fit both times.
  final measures = measuresFor(before).length <= measuresFor(now).length
      ? measuresFor(now)
      : measuresFor(before);
  final judged = [
    for (final measure in measures) ?_compare(measure, before, now),
  ];
  if (judged.isEmpty) return nothing;
  final direction = together(
    [for (final it in judged) it.measure],
    [...before, ...now],
    (measure) => _compare(measure, before, now)!.direction,
  ).direction;
  final shown = judged.firstWhere(
    (it) => it.direction == direction,
    orElse: () => judged.first,
  );
  return TestResult._(
    switch (direction) {
      Direction.up => TestOutcome.better,
      Direction.down => TestOutcome.worse,
      Direction.unclear => TestOutcome.cannotTell,
    },
    measure: shown.measure,
    before: shown.before,
    now: shown.now,
  );
}

({Measure measure, double before, double now, Direction direction})? _compare(
  Measure measure,
  List<WorkoutValue> allBefore,
  List<WorkoutValue> allNow,
) {
  final before = having(measure, allBefore), now = having(measure, allNow);
  if (before.length < fewestWorkoutsBefore || now.length < fewestWorkoutsNow) {
    return null;
  }
  final onePercent = onePercentOf(measure, before);
  final doubt = onePercent * formulaDoubt(measure, before, now);
  final all = [
    for (final it in before) (isNow: false, value: measure.of(it)!),
    for (final it in now) (isNow: true, value: measure.of(it)!),
  ];
  ({double before, double after, Change change}) levels(
    List<({bool isNow, double value})> some,
  ) => compareLevels(
    [
      for (final it in some)
        if (!it.isNow) it.value,
    ],
    [
      for (final it in some)
        if (it.isNow) it.value,
    ],
    smallestScatter: onePercent * smallestScatterPercent,
  );
  final whole = levels(all);
  return (
    measure: measure,
    before: whole.before,
    now: whole.after,
    direction: withoutAnyOne(all, (some) {
      final sure = levels(some).change.sureAmount(Sureness.normal);
      return sure > doubt
          ? Direction.up
          : sure < -doubt
          ? Direction.down
          : Direction.unclear;
    }),
  );
}

String _daysAfter(String day, int days) =>
    DateTime.parse('${day}T12:00:00Z')
        .add(Duration(days: days))
        .toIso8601String()
        .split('T')[0];
