// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/test_result.dart';

import 'made_up_people.dart';

typedef Session = (int day, double weight, int reps);

/// A test from day 60 to day 116.
TestResult _result(Iterable<Session> sessions, {bool moreIsStronger = true}) =>
    resultOfTest(
      valuesOf([
        for (final (day, weight, reps) in sessions)
          workoutOn(day, [kilos(weight, reps)]),
      ], now: onDay(1000)),
      startDay: onDay(60).day,
      endsDay: onDay(116).day,
      moreIsStronger: moreIsStronger,
    );

List<Session> _every4Days(int until, (double, int) Function(int day) make) => [
  for (var day = 4; day <= until; day += 4) (day, make(day).$1, make(day).$2),
];

void main() {
  test('it lasts eight weeks', () {
    expect(endOfTest('2026-12-29'), '2027-02-23');
  });

  test('clearly better, clearly worse, too small to tell', () {
    TestResult after(double weight) => _result(
      _every4Days(116, (day) => (day <= 60 ? 80 : weight, 8 - day ~/ 4 % 2)),
    );
    final better = after(87.5);
    expect(better.outcome, TestOutcome.better);
    expect(better.measure, Measure.estimatedMax);
    expect(better.before, closeTo(100000, 1500));
    expect(better.now, closeTo(109000, 1500));
    expect(after(72.5).outcome, TestOutcome.worse);
    final same = after(80);
    expect(same.outcome, TestOutcome.cannotTell);
    expect(same.now, isNotNull);
  });

  test('less help is not called worse', () {
    final sessions = _every4Days(116, (day) => (day <= 60 ? 40 : 30, 8));
    expect(_result(sessions).outcome, TestOutcome.worse);
    final result = _result(sessions, moreIsStronger: false);
    expect(result.outcome, TestOutcome.cannotTell);
    expect(result.now, isNull);
  });

  test('before are 56 days with the first of the test, now the last 28', () {
    // Just enough workouts, so that one outside its days is one too few.
    bool isEnough({
      int first = 5,
      int start = 60,
      int now = 89,
      int end = 116,
    }) =>
        _result([
          for (final day in [
            first,
            20,
            30,
            40,
            50,
            start,
            75,
            now,
            100,
            110,
            end,
          ])
            (day, 80, 8),
        ]).now !=
        null;
    expect(isEnough(), isTrue);
    expect(isEnough(first: 4), isFalse);
    expect(isEnough(start: 61), isFalse);
    expect(isEnough(now: 88), isFalse);
    expect(isEnough(end: 117), isFalse);
  });

  test('later workouts change nothing', () {
    final sessions = _every4Days(116, (day) => (80, 8));
    expect(
      _result([
        ...sessions,
        for (var day = 117; day < 150; day += 3) (day, 120, 8),
      ]).outcome,
      TestOutcome.cannotTell,
    );
  });

  test('one great workout is not enough', () {
    for (var great = 92; great <= 116; great += 4) {
      expect(
        _result(
          _every4Days(
            116,
            (day) => (day == great ? 110 : 80, 8 - day ~/ 4 % 2),
          ),
        ).outcome,
        TestOutcome.cannotTell,
      );
    }
  });

  test('a break or too few workouts: cannot tell, without numbers', () {
    final sessions = _every4Days(116, (day) => (day <= 60 ? 80 : 90, 8));
    for (final some in [
      sessions.where((it) => it.$1 < 64 || it.$1 > 80),
      sessions.where((it) => it.$1 <= 95),
      sessions.where((it) => it.$1 > 44),
      const <Session>[],
    ]) {
      final result = _result(some);
      expect(result.outcome, TestOutcome.cannotTell);
      expect(result.now, isNull);
    }
  });

  test('fewer repetitions without kilos are not called worse', () {
    TestOutcome after(int reps) => resultOfTest(
      valuesOf([
        for (final (day, _, reps) in _every4Days(
          116,
          (day) => (0, day <= 60 ? 12 : reps),
        ))
          workoutOn(day, [Effort(reps: reps)], kind: ExerciseKind.reps),
      ], now: onDay(1000)),
      startDay: onDay(60).day,
      endsDay: onDay(116).day,
      moreIsStronger: true,
    ).outcome;
    expect(after(7), TestOutcome.cannotTell);
    expect(after(17), TestOutcome.better);
  });

  test('long sets: more weight counts, unless the repetitions pay for it', () {
    TestResult after(double weight, int reps) => _result(
      _every4Days(116, (day) => day <= 60 ? (40, 20) : (weight, reps)),
    );
    expect(after(45, 20).outcome, TestOutcome.better);
    expect(after(45, 20).measure, Measure.weight);
    expect(after(45, 14).outcome, TestOutcome.cannotTell);
    expect(after(40, 24).measure, Measure.reps);
  });

  test('fewer repetitions with more weight are not better by the formula', () {
    // 80 × 10 = 106.7, 95 × 5 = 110.8.
    expect(
      _result(_every4Days(116, (day) => day <= 60 ? (80, 10) : (95, 5)))
          .outcome,
      TestOutcome.cannotTell,
    );
  });
}
