// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// How often the rules are wrong. A normal run takes few people and only
/// guards the limits; the numbers in `docs/PROGRESS_RULES.md` come from
/// `flutter test --dart-define=people=150 test/domain/progress/rates_test.dart`,
/// which also measures the lines without a limit and prints everything.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/progress/test_result.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import 'made_up_people.dart';
import 'rates.dart';

const _people = int.fromEnvironment('people', defaultValue: 12);
const _measuresAll = bool.hasEnvironment('people');

double _steady(int day) => 100;
double Function(int day) _aMonth(double percent) =>
    (day) => 100 + percent * day / 30.4;

/// Gets to [percent] more within the eight weeks from [start] on.
double Function(int day) _gain(double percent, int start) =>
    (day) => day < start ? 100 : 100 + percent * min(1, (day - start) / 56);

final Map<String, Make> _nothingChanges = {
  'to the limit, scatter 2 %': (it) =>
      Person(it, strength: _steady, scatter: 2),
  'to the limit, scatter 4.2 %': (it) =>
      Person(it, strength: _steady, scatter: 4.2),
  'long sets, scatter 3 %': (it) =>
      Person(it, strength: _steady, style: Style.longSets),
  'stops at the plan, scatter 2 %': (it) =>
      Person(it, strength: _steady, scatter: 2, style: Style.asPlanned),
  'stops at the plan, scatter 4.2 %': (it) =>
      Person(it, strength: _steady, scatter: 4.2, style: Style.asPlanned),
  'bad days in rows, a little': (it) =>
      Person(it, strength: _steady, badSpells: 0.3),
  'bad days in rows, a lot': (it) =>
      Person(it, strength: _steady, badSpells: 0.6),
  'once a week': (it) => Person(it, strength: _steady, daysBetween: const [7]),
  'every fourth week 15 % lighter': (it) =>
      Person(it, strength: (day) => day ~/ 7 % 4 == 3 ? 85 : 100),
  'two weeks away every 90 days': (it) => Person(
    it,
    strength: (day) => switch (day % 90) {
      < 14 => 100,
      < 28 => 95 + 5 * (day % 90 - 14) / 14,
      _ => 100,
    },
    isAway: (day) => day % 90 < 14,
  ),
};

final Map<String, Make> _somethingChanges = {
  '1 % a month stronger': (it) => Person(it, strength: _aMonth(1)),
  '2 % a month stronger': (it) => Person(it, strength: _aMonth(2)),
  '4 % a month stronger': (it) => Person(it, strength: _aMonth(4)),
  if (_measuresAll)
    '1 % a month weaker': (it) => Person(it, strength: _aMonth(-1)),
};

/// Those who train an exercise seldom, looked at on every day.
final Map<String, Make> _seldom = {
  for (final (often, days) in [
    ('every 10 days', const [10]),
    ('every 5 to 16 days', const [7, 14, 5, 10, 16, 9]),
  ])
    for (final (change, percent) in [
      ('nothing changes', 0.0),
      if (_measuresAll) ('1 % a month stronger', 1.0),
      ('2 % a month stronger', 2.0),
      if (_measuresAll) ('1 % a month weaker', -1.0),
    ])
      for (final scatter in [2.0, if (_measuresAll) 4.2])
        '$often, $change, scatter $scatter %': (it) => Person(
          it,
          strength: _aMonth(percent),
          daysBetween: days,
          scatter: scatter,
        ),
};

final Map<String, Person Function(int seed, int start)> _tests = {
  'no effect, scatter 2 %': (it, _) =>
      Person(it, strength: _steady, scatter: 2),
  'no effect, scatter 4.2 %': (it, _) =>
      Person(it, strength: _steady, scatter: 4.2),
  'no effect, long sets': (it, _) =>
      Person(it, strength: _steady, style: Style.longSets),
  'no effect, stops at the plan': (it, _) =>
      Person(it, strength: _steady, style: Style.asPlanned),
  'no effect, one more set': (it, start) =>
      Person(it, strength: _steady, setsOn: (day) => day > start ? 4 : 3),
  'no effect, bad days in rows, a lot': (it, _) =>
      Person(it, strength: _steady, badSpells: 0.6),
  if (_measuresAll)
    for (final (word, style) in [
      ('to the limit', Style.toTheLimit),
      ('stops at the plan', Style.asPlanned),
    ])
      for (final percent in [1.0, 2.0])
        'no effect, $word, but $percent % a month anyway': (it, _) =>
            Person(it, strength: _aMonth(percent), style: style),
  for (final (percent, scatter) in [
    if (_measuresAll) ...[(2.5, 2.0), (5.0, 2.0)],
    (10.0, 2.0),
    if (_measuresAll) ...[(2.5, 4.2), (5.0, 4.2), (10.0, 4.2)],
  ])
    '$percent % more, scatter $scatter %': (it, start) =>
        Person(it, strength: _gain(percent, start), scatter: scatter),
};

void main() {
  test('a year in which nothing changes', () {
    for (final MapEntry(key: name, value: make) in _nothingChanges.entries) {
      final rates = YearOfLooks(make, people: _people);
      debugPrint('$name: $rates');
      expect(rates.ofLooks[TrendState.falling], lessThan(5), reason: name);
      expect(rates.askedWhyWeaker, lessThan(1.5), reason: name);
    }
  }, timeout: Timeout.none);

  test('a year with a slow change', () {
    for (final MapEntry(key: name, value: make) in _somethingChanges.entries) {
      final rates = YearOfLooks(make, people: _people);
      debugPrint('$name: $rates');
      if (name.contains('stronger')) {
        expect(rates.ofLooks[TrendState.falling], lessThan(1), reason: name);
      }
    }
  }, timeout: Timeout.none);

  test('a year of training seldom', () {
    for (final MapEntry(key: name, value: make) in _seldom.entries) {
      final rates = YearOfLooks(make, people: _people, everyDay: true);
      debugPrint('$name: $rates');
      if (!name.contains('weaker')) {
        expect(rates.ofLooks[TrendState.falling], lessThan(2), reason: name);
      }
      if (name.contains('2 % a month stronger')) {
        expect(rates.ofLooks[TrendState.flat], lessThan(15), reason: name);
      }
    }
  }, timeout: Timeout.none);

  test('a fall is seen', () {
    for (final (percent, days, scatter) in [
      if (_measuresAll) ...[(5, 42, 2.0), (5, 42, 4.2)],
      (10, 42, 2.0),
      (10, 42, 4.2),
      (10, 21, 3.0),
    ]) {
      final seen = fallSeen(
        (it) => Person(
          it,
          scatter: scatter,
          strength: (day) =>
              day < 120 ? 100 : 100 - percent * min(1, (day - 120) / days),
        ),
        people: _people,
        from: 120,
        within: 91,
      );
      debugPrint('$percent % weaker in $days days, scatter $scatter %: $seen');
      if (percent == 10) expect(seen.percent, greaterThan(80));
    }
  }, timeout: Timeout.none);

  test('the result of a test, started when the app says "no change"', () {
    for (final MapEntry(key: name, value: make) in _tests.entries) {
      final (:share, :tested) = testRates(
        make,
        people: 4 * _people,
        onlyIfFlat: true,
      );
      debugPrint('$name: $share of $tested');
      if (name.startsWith('no effect') && !name.contains('anyway')) {
        expect(share[TestOutcome.better], lessThan(25), reason: name);
      }
      if (name == '10.0 % more, scatter 2.0 %') {
        expect(share[TestOutcome.better], greaterThan(80));
      }
    }
  }, timeout: Timeout.none);
}
