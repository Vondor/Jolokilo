// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// How often the rules are right about [made_up_people.dart].
library;

import 'dart:math';

import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/test_result.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import 'made_up_people.dart';

typedef Make = Person Function(int seed);

const firstLook = longDays;
const year = 365;

/// What the app would say after every workout of a year, in percent; with
/// [everyDay] on every day, as for somebody who opens the page at any time.
final class YearOfLooks {
  YearOfLooks(
    Make make, {
    required int people,
    Experience? experience,
    bool everyDay = false,
  }) {
    var looks = 0, askedTimes = 0;
    final said = {for (final it in TrendState.values) it: 0};
    final once = {for (final it in TrendState.values) it: 0};
    for (var seed = 0; seed < people; seed++) {
      final workouts = make(seed).train(firstLook + year);
      final values = valuesOf(workouts, now: onDay(firstLook + year));
      final seen = <TrendState>{};
      var restUntil = 0;
      final days = [
        for (final it in values) it.started.utc.difference(onDay(0).utc).inDays,
      ];
      for (var day = firstLook; day < firstLook + year; day++) {
        if (!everyDay && !days.contains(day)) continue;
        final state = trendOf(
          values.sublist(0, days.where((it) => it <= day).length),
          now: onDay(day),
          moreIsStronger: true,
          experience: experience ?? Experience.experienced,
        ).state;
        looks++;
        said[state] = said[state]! + 1;
        seen.add(state);
        if (state == TrendState.falling && day >= restUntil) {
          askedTimes++;
          restUntil = day + recentDays;
        }
      }
      for (final it in seen) {
        once[it] = once[it]! + 1;
      }
    }
    ofLooks = {for (final it in said.entries) it.key: 100 * it.value / looks};
    atLeastOnce = {
      for (final it in once.entries) it.key: 100 * it.value / people,
    };
    askedWhyWeaker = askedTimes / people;
  }

  /// The share of all looks.
  late final Map<TrendState, double> ofLooks;

  /// The share of people who saw it at least once in the year.
  late final Map<TrendState, double> atLeastOnce;

  /// How often a person is asked "you're getting weaker" in the year.
  late final double askedWhyWeaker;

  @override
  String toString() =>
      '${[for (final it in TrendState.values) '${it.name} ${ofLooks[it]!.toStringAsFixed(1)} % of looks, ${atLeastOnce[it]!.toStringAsFixed(1)} % once'].join('; ')}; '
      'asked ${askedWhyWeaker.toStringAsFixed(2)}';
}

/// The result of a test from day 91 on, in percent. With [onlyIfFlat] only for
/// those to whom the app says "no change" at some time in the half year after
/// day 91; the test starts then. [strength] gets the day of the start.
({Map<TestOutcome, double> share, int tested}) testRates(
  Person Function(int seed, int start) make, {
  required int people,
  bool onlyIfFlat = false,
}) {
  const lastStart = firstLook + 182;
  final counted = {for (final it in TestOutcome.values) it: 0};
  var tested = 0;
  for (var seed = 0; seed < people; seed++) {
    int? start = firstLook;
    if (onlyIfFlat) {
      // The same person without the change; the days before are the same.
      final values = valuesOf(
        make(seed, 100000).train(lastStart),
        now: onDay(lastStart),
      );
      start = null;
      for (final (i, it) in values.indexed) {
        final day = it.started.utc.difference(onDay(0).utc).inDays;
        if (day >= firstLook - daysMissingForFlat &&
            trendOf(
                  values.sublist(0, i + 1),
                  now: it.started,
                  moreIsStronger: true,
                ).state ==
                TrendState.flat) {
          start = day;
          break;
        }
      }
    }
    if (start == null) continue;
    tested++;
    final end = start + testDays;
    final outcome = resultOfTest(
      valuesOf(make(seed, start).train(end + 1), now: onDay(end + 1)),
      startDay: onDay(start).day,
      endsDay: onDay(end).day,
      moreIsStronger: true,
    ).outcome;
    counted[outcome] = counted[outcome]! + 1;
  }
  return (
    share: {
      for (final it in counted.entries) it.key: 100 * it.value / max(1, tested),
    },
    tested: tested,
  );
}

/// After how many days a fall that starts on day [from] is seen, for those for
/// whom it is within [within] days; and their share.
({double percent, int? medianDays}) fallSeen(
  Make make, {
  required int people,
  required int from,
  required int within,
}) {
  final after = <int>[];
  for (var seed = 0; seed < people; seed++) {
    final values = valuesOf(
      make(seed).train(from + within + 1),
      now: onDay(from + within + 1),
    );
    for (final (i, it) in values.indexed) {
      final day = it.started.utc.difference(onDay(0).utc).inDays;
      if (day > from &&
          trendOf(
                values.sublist(0, i + 1),
                now: it.started,
                moreIsStronger: true,
              ).state ==
              TrendState.falling) {
        after.add(day - from);
        break;
      }
    }
  }
  after.sort();
  return (
    percent: 100 * after.length / people,
    medianDays: after.isEmpty ? null : after[after.length ~/ 2],
  );
}
