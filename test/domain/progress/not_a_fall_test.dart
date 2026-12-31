// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What pulls the numbers down although nobody has to have got weaker, and
/// what does not hide a real fall.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import 'made_up_people.dart';

typedef _Day = ({double weight, int reps, String? plan, int place});

/// Twice a week for 13 weeks; [make] gets the day and the number of the
/// workout.
Trend _trend(_Day Function(int day, int index) make, {int days = 91}) {
  final done = <DoneInWorkout>[];
  for (var (day, i) = (0, 0); day < days; day += i++ % 2 == 0 ? 3 : 4) {
    final it = make(day, i);
    done.add((
      workoutId: '$day',
      started: onDay(day),
      kind: ExerciseKind.weightAndReps,
      done: [kilos(it.weight, it.reps)],
      planId: it.plan,
      place: it.place,
    ));
  }
  final now = onDay(days - 1, hour: 20);
  return trendOf(valuesOfDone(done, now: now), now: now, moreIsStronger: true);
}

_Day _on(double weight, int i, {String? plan = 'A', int place = 0}) =>
    (weight: weight, reps: 8 - i % 2, plan: plan, place: place);

/// Even steps down, 80 to 65 kg.
double _down(int day) => 80 - (day ~/ 15) * 2.5;

void main() {
  test('a real fall is seen, in one plan, in two, and without one', () {
    for (final plan in <String? Function(int i)>[
      (_) => 'A',
      (_) => null,
      (i) => i.isEven ? 'A' : 'B',
    ]) {
      final trend = _trend((day, i) => _on(_down(day), i, plan: plan(i)));
      expect(trend.state, TrendState.falling);
    }
  });

  test('a light plan that comes in beside the heavy one is no fall', () {
    for (var start = 7; start < 26; start++) {
      final trend = _trend(
        (day, i) => i >= start && i.isOdd
            ? _on(60, i, plan: 'light')
            : _on(80, i, plan: 'heavy'),
      );
      expect(trend.state, isNot(TrendState.falling), reason: 'from $start');
    }
  });

  test('a light plan in the place of the heavy one is no fall', () {
    var changed = 0;
    for (var start = 1; start < 26; start++) {
      for (final wasMixed in [true, false]) {
        final trend = _trend(
          (day, i) => i >= start || wasMixed && i.isOdd
              ? _on(60, i, plan: 'light')
              : _on(80, i, plan: 'heavy'),
        );
        expect(trend.state, isNot(TrendState.falling), reason: 'from $start');
        if (trend.missing == Missing.changedTraining) changed++;
      }
    }
    expect(changed, greaterThan(0));
  });

  test('later in the workout than before: not compared', () {
    _Day at(int day, int i, {required bool isMoved}) =>
        _on(day < 45 ? 80 : 72.5, i, place: isMoved && day >= 45 ? 3 : 0);
    expect(
      _trend((day, i) => at(day, i, isMoved: true)).missing,
      Missing.changedTraining,
    );
    expect(
      _trend((day, i) => at(day, i, isMoved: false)).state,
      TrendState.falling,
    );
    // Earlier than before makes nobody weaker.
    expect(
      _trend((day, i) => _on(_down(day), i, place: day < 45 ? 3 : 0)).state,
      TrendState.falling,
    );
  });

  test('moved to a later place: no fall, whenever that was', () {
    for (var moved = 4; moved < 91; moved++) {
      for (final places in [1, 2, 3]) {
        final trend = _trend(
          (day, i) => day < moved
              ? _on(80, i, place: 1)
              : _on(80 - 2.5 * places, i, place: 1 + places),
        );
        expect(
          trend.state,
          isNot(TrendState.falling),
          reason: '$places later from day $moved',
        );
      }
    }
  });

  test('moved two places back, 5 % less: hardly anybody is asked', () {
    var asked = 0;
    for (var seed = 0; seed < 30; seed++) {
      final person = Person(seed, strength: (day) => day < 90 ? 100 : 95);
      final values = [
        for (final it in valuesOf(person.train(200), now: onDay(200)))
          WorkoutValue(
            workoutId: it.workoutId,
            started: it.started,
            done: it.done,
            best: it.best,
            estimatedMax: it.estimatedMax,
            planId: 'A',
            place: it.started.utc.isBefore(onDay(90, hour: 0).utc) ? 0 : 2,
          ),
      ];
      final isAsked = [
        for (final (i, it) in values.indexed)
          if (!it.started.utc.isBefore(onDay(90, hour: 0).utc))
            trendOf(
                  values.sublist(0, i + 1),
                  now: it.started,
                  moreIsStronger: true,
                ).state ==
                TrendState.falling,
      ].contains(true);
      if (isAsked) asked++;
    }
    expect(asked, lessThanOrEqualTo(2));
  });

  test('a real fall is seen although the place changes', () {
    // Moved early on, and now one place, now the next.
    for (final place in <int Function(int day, int i)>[
      (day, _) => day < 14 ? 0 : 2,
      (_, i) => i % 3 == 0 ? 1 : 0,
      (_, i) => i % 4,
    ]) {
      final trend = _trend(
        (day, i) => _on(_down(day), i, place: place(day, i)),
      );
      expect(trend.state, TrendState.falling);
    }
  });

  test('light weeks, also at the end, are no fall', () {
    for (var end = 60; end <= 91; end++) {
      final trend = _trend(
        (day, i) => _on(day ~/ 7 % 4 == 3 ? 60 : 80, i),
        days: end,
      );
      expect(trend.state, isNot(TrendState.falling), reason: 'until $end');
    }
  });

  test('one or two bad days in a row at the end are no fall', () {
    for (var end = 22; end <= 91; end++) {
      for (final bad in [1, 2]) {
        final count = [
          for (var (day, i) = (0, 0); day < end; day += i++ % 2 == 0 ? 3 : 4)
            day,
        ].length;
        final trend = _trend(
          (day, i) => i >= count - bad ? _on(65, i) : _on(80, i),
          days: end,
        );
        expect(
          trend.state,
          isNot(TrendState.falling),
          reason: '$bad bad, day $end',
        );
      }
    }
  });
}
