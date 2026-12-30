// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import 'made_up_people.dart';

typedef Session = (int day, double weight, int reps);

/// The histories of the approved pictures.
const _flat = <Session>[
  (0, 80, 8), (4, 80, 7), (9, 80, 8), (14, 80, 8), (18, 82.5, 6), //
  (25, 80, 7), (30, 80, 8), (35, 80, 8), (42, 82.5, 6), (49, 80, 8),
  (56, 80, 7), (60, 80, 8), (67, 80, 8), (74, 82.5, 6), (81, 80, 7),
  (88, 80, 8),
];
const _rising = <Session>[
  (0, 85, 8), (5, 85, 8), (9, 87.5, 8), (16, 90, 7), (21, 90, 8), //
  (28, 92.5, 8), (33, 92.5, 8), (42, 95, 8), (47, 95, 8), (56, 97.5, 8),
  (63, 97.5, 8), (70, 100, 7), (77, 100, 8), (84, 100, 8), (88, 100, 8),
];
const _falling = <Session>[
  (0, 80, 8), (6, 80, 8), (13, 80, 9), (20, 82.5, 8), (28, 82.5, 8), //
  (35, 82.5, 8), (42, 82.5, 8), (49, 80, 8), (56, 80, 7), (63, 77.5, 7),
  (70, 77.5, 6), (77, 75, 7), (84, 75, 6), (88, 72.5, 6),
];

List<WorkoutValue> _values(
  Iterable<Session> sessions, {
  required int on,
  required ExerciseKind kind,
}) => valuesOf([
  for (final (day, weight, reps) in sessions)
    workoutOn(day, [
      switch (kind) {
        ExerciseKind.weightAndReps => kilos(weight, reps),
        ExerciseKind.reps => Effort(reps: reps),
        ExerciseKind.seconds => Effort(seconds: reps),
      },
    ], kind: kind),
], now: onDay(on));

Trend _trend(
  Iterable<Session> sessions, {
  int? on,
  ExerciseKind kind = ExerciseKind.weightAndReps,
  Experience experience = Experience.experienced,
  String? countFrom,
  bool moreIsStronger = true,
}) => trendOf(
  _values(sessions, on: on ?? sessions.last.$1, kind: kind),
  now: onDay(on ?? sessions.last.$1),
  experience: experience,
  countFrom: countFrom,
  moreIsStronger: moreIsStronger,
);

/// Twice a week from day 0 on.
List<Session> _every(int days, Session Function(int day, int index) make) => [
  for (var (day, i) = (0, 0); day < days; day += i++ % 2 == 0 ? 3 : 4)
    make(day, i),
];

void main() {
  test('the approved pictures', () {
    final flat = _trend(_flat);
    expect(flat.state, TrendState.flat);
    expect(flat.days, 88);
    expect(flat.measure, Measure.estimatedMax);

    final rising = _trend(_rising);
    expect(rising.state, TrendState.rising);
    expect(rising.percent, closeTo(17, 3));

    expect(_trend(_falling).state, TrendState.falling);
    expect(_trend(_falling).percent, lessThan(-8));
  });

  test('two workouts are not enough, and none is neither', () {
    expect(_trend(_flat.take(2)).missing, Missing.workouts);
    expect(
      trendOf(const [], now: onDay(1), moreIsStronger: true).missing,
      Missing.workouts,
    );
  });

  test('exactly the same numbers for 3 months are "no change"', () {
    final trend = _trend(_every(89, (day, _) => (day, 60, 8)));
    expect(trend.state, TrendState.flat);
    expect(trend.percent, 0);
  });

  test('six flat weeks are too short, except for a beginner', () {
    final sessions = _every(42, (day, _) => (day, 60, 8));
    expect(_trend(sessions).missing, Missing.time);
    expect(
      _trend(sessions, experience: Experience.beginner).state,
      TrendState.flat,
    );
  });

  test('one workout never decides, wherever it is and however bad', () {
    final steady = _every(91, (day, i) => (day, 80, 8 - i % 2));
    for (var bad = 0; bad < steady.length; bad++) {
      for (final (weight, reps) in [(40.0, 3), (75.0, 6), (120.0, 9)]) {
        final sessions = [...steady]..[bad] = (steady[bad].$1, weight, reps);
        for (var until = 6; until <= sessions.length; until++) {
          expect(
            _trend(sessions.take(until)).state,
            isIn([TrendState.flat, TrendState.notEnough]),
            reason: '$weight × $reps as workout $bad of $until',
          );
        }
      }
    }
  });

  test('one bad day does not hide a trend', () {
    final sessions = [..._rising]..[13] = (84, 60, 4);
    expect(_trend(sessions).state, TrendState.rising);
  });

  test('the distance between dots is the real time', () {
    // The same results; once evenly over 3 months, once all but the first two
    // squeezed into the end. Order alone would say the same for both.
    final squeezed = [
      for (final (i, (_, weight, reps)) in _rising.indexed)
        (i < 2 ? i * 3 : 10 + i * 2, weight, reps),
    ];
    expect(_trend(squeezed).days, lessThan(45));
    expect(_trend(_rising).days, 88);
  });

  group('breaks', () {
    test('what was before one is not compared', () {
      final sessions = <Session>[
        ..._every(60, (day, _) => (day, 100, 8)),
        for (var i = 0; i < 5; i++) (90 + 3 * i, 85, 8),
      ];
      final trend = _trend(sessions);
      expect(trend.missing, Missing.workouts);
      expect(trend.from, hasLength(5));
    });

    test('20 days are none, 21 are one', () {
      List<Session> pause(int days) => [
        ..._every(60, (day, _) => (day, 100, 8)),
        (59 + days, 100, 8),
      ];
      final last = _every(60, (day, _) => (day, 100, 8)).last.$1;
      expect(last, 59);
      expect(_trend(pause(20)).from.length, greaterThan(10));
      expect(_trend(pause(21)).from, hasLength(1));
    });

    test('nothing for three weeks: the app cannot say how it is now', () {
      expect(_trend(_falling, on: 88 + 20).state, TrendState.falling);
      expect(_trend(_falling, on: 88 + 21).missing, Missing.recentWorkouts);
    });

    test('after a fresh start only what follows counts', () {
      final trend = _trend(_falling, countFrom: onDay(70).day);
      expect(trend.missing, Missing.workouts);
      expect(trend.from, hasLength(4));
    });
  });

  group('a wrong clock', () {
    test('a workout from the future or from long ago changes nothing', () {
      final right = _trend(_falling);
      expect(
        _trend([(-9000, 10, 5), ..._falling, (5000, 200, 5)], on: 88).percent,
        right.percent,
      );
    });

    test('a phone years ahead gives no alarm', () {
      expect(_trend(_falling, on: 3000).missing, Missing.recentWorkouts);
    });
  });

  group('long sets are compared directly', () {
    test('more weight, or more repetitions with the same weight', () {
      final heavier = _trend(
        _every(89, (day, i) => (day, 40 + 2.5 * (i ~/ 6), 15)),
      );
      expect(heavier.state, TrendState.rising);
      expect(heavier.measure, Measure.weight);

      final longer = _trend(_every(89, (day, i) => (day, 40, 12 + i ~/ 4)));
      expect(longer.state, TrendState.rising);
      expect(longer.measure, Measure.reps);
    });

    test('more weight with far fewer repetitions says nothing', () {
      final trend = _trend(
        _every(
          89,
          (day, i) => (day, 40 + 2.5 * (i ~/ 5), 24 - 2 * (i ~/ 5) - i % 2),
        ),
      );
      expect(trend.state, TrendState.notEnough);
      expect(trend.missing, Missing.sameWay);
    });

    test('no weight at first: repetitions, then plates', () {
      expect(
        _trend(_every(89, (day, i) => (day, 0, 6 + i ~/ 6))).state,
        TrendState.rising,
      );
      expect(
        _trend(_every(89, (day, i) => (day, i < 12 ? 0 : 5, 8))).state,
        TrendState.rising,
      );
    });
  });

  test('mostly 0 kg and a few plates: no absurd percent, no line below 0', () {
    for (final (from, to, state) in [
      (0.0, 5.0, TrendState.rising),
      (5.0, 0.0, TrendState.falling),
    ]) {
      final trend = _trend(
        _every(89, (day, i) => (day, i < 14 ? from : to, 8)),
      );
      expect(trend.state, state);
      expect(trend.percent.abs(), inInclusiveRange(5, 15));
      expect(trend.line!.start.value, greaterThanOrEqualTo(0));
      expect(trend.line!.end.value, greaterThanOrEqualTo(0));
    }
  });

  test('help: nothing is said, whichever way the numbers go', () {
    // 40 kg of help down to 20 is stronger, up from 20 is weaker.
    for (final kilosOf in <double Function(int)>[
      (i) => 40.0 - 2.5 * (i ~/ 3),
      (i) => 20.0 + 2.5 * (i ~/ 3),
      (_) => 30,
    ]) {
      final trend = _trend(
        _every(89, (day, i) => (day, kilosOf(i), 8)),
        moreIsStronger: false,
      );
      expect(trend.state, TrendState.notEnough);
      expect(trend.missing, Missing.direction);
      expect(trend.line, isNull);
      expect(trend.from, isNotEmpty);
    }
  });

  test('repetitions and seconds without weight', () {
    for (final kind in [ExerciseKind.reps, ExerciseKind.seconds]) {
      final start = kind == ExerciseKind.reps ? 6 : 40;
      Trend of(int Function(int i) more) =>
          _trend(_every(89, (day, i) => (day, 0, start + more(i))), kind: kind);
      expect(of((i) => i ~/ 3).state, TrendState.rising);
      expect(of((i) => i % 2).state, TrendState.flat);
      // More weight on the belt would look the same.
      expect(of((i) => -(i ~/ 6)).state, TrendState.notEnough);
      expect(of((i) => -(i ~/ 6)).missing, Missing.hiddenLoad);
    }
  });

  test('from 10 repetitions to 5 is no fall by the formula alone', () {
    // 80 × 10 and 88 × 5 give 106.7 and 102.7: 4 % apart, only by the formula.
    final trend = _trend(
      _every(89, (day, i) => i < 13 ? (day, 80, 10) : (day, 88, 5)),
    );
    expect(trend.state, TrendState.notEnough);
  });

  test('one step up, or down, that is kept is no "no change"', () {
    for (final (step, state) in [
      (2.5, TrendState.rising),
      (5.0, TrendState.rising),
      (-5.0, TrendState.falling),
    ]) {
      final trend = _trend(
        _every(89, (day, i) => (day, i < 13 ? 100 : 100 + step, 8)),
      );
      expect(trend.state, state, reason: '$step');
    }
  });

  test('very different results are named, not called "no change"', () {
    final trend = _trend(
      _every(89, (day, i) => (day, const [70.0, 90.0, 82.5, 75.0][i % 4], 8)),
    );
    expect(trend.missing, Missing.steadiness);
  });

  test('dots that cover fewer days have to be steadier for "no change"', () {
    Trend of(List<int> days, double off) => _trend([
      for (final (i, day) in days.indexed)
        (day, 100 + const [0, 1, -1, 1, 0, -1, 1, -1][i] * off, 8),
    ], on: 101);
    // The training began before the 91 days, but in them the first and the
    // last workout are only 63 days apart.
    const short = [0, 19, 38, 48, 58, 66, 74, 82];
    expect(of(short, 0.8).state, TrendState.flat);
    expect(of(short, 0.8).days, 63);
    expect(of(short, 1.2).missing, Missing.steadiness);
    // The same results over the whole time are enough.
    const long = [0, 14, 28, 42, 56, 70, 84, 99];
    expect(of(long, 1.2).state, TrendState.flat);
    expect(of(long, 1.2).days, 85);
  });
}
