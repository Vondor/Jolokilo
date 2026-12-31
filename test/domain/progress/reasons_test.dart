// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Every reason why nothing is said has to be true for whoever reads it, on
/// every day and below a chart of any length.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/day.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/exercise_progress.dart';
import 'package:jolokilo/domain/progress/judging.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import 'made_up_people.dart';

double Function(int day) _aMonth(double percent) =>
    (day) => 100 + percent * day / 30.4;

const _squat = KnownExercise(
  id: 'squat',
  names: {'en': 'Squat'},
  kind: ExerciseKind.weightAndReps,
  muscles: {},
  checkState: CheckState.notChecked,
  equipment: 'barbell',
);

/// With [isMixed] every third workout has a set too long for an estimate.
List<DoneInWorkout> _doneBy(Person person, {required bool isMixed}) => [
  for (final (i, it) in person.train(500).indexed)
    (
      workoutId: it.workout.id,
      started: it.workout.started,
      kind: it.kind,
      planId: null,
      place: null,
      done: isMixed && i % 3 == 0
          ? [kilos(100, 15)]
          : [for (final set in it.sets) set.done],
    ),
];

final _people = <String, Person Function(int seed)>{
  for (final (often, days) in const [
    ('twice a week', [3, 4]),
    ('once a week', [7]),
    ('once a week, not on the same day', [6, 9, 7, 5, 8]),
    ('every 10 days', [10]),
    ('every 18 days', [18]),
    ('irregular', [7, 14, 2, 5, 19, 10, 1, 16, 9]),
    ('with breaks', [7, 7, 7, 7, 7, 7, 7, 7, 25, 5, 5, 5, 5, 5, 5, 40]),
  ])
    for (final percent in [0.0, 2.0, -1.0])
      for (final style in Style.values)
        '$often, $percent % a month, ${style.name}': (seed) => Person(
          seed,
          strength: _aMonth(percent),
          daysBetween: days,
          style: style,
        ),
};

void main() {
  test('each reason is true, and the list says the same', () {
    final said = <Object, int>{};
    for (final MapEntry(key: name, value: make) in _people.entries) {
      for (var seed = 0; seed < 2; seed++) {
        final all = _doneBy(make(seed), isMixed: seed == 1);
        for (var day = 1; day < 500; day += 9) {
          final now = onDay(day, hour: 20);
          final done = [
            for (final it in all)
              if (!it.started.utc.isAfter(now.utc)) it,
          ];
          final page = ExerciseProgress(
            _squat,
            done: done,
            answers: const [],
            now: now,
          );
          final glance = ExerciseGlance(
            _squat,
            recent: [
              for (final it in done)
                if (daysSince(it.started.day, today: now.day) <= daysThatMatter)
                  it,
            ],
            lastDay: page.values.last.day,
            answers: const [],
            now: now,
          );
          final reason = '$name, person $seed, day $day';
          final trend = page.trend;
          expect(glance.trend.state, trend.state, reason: reason);
          expect(glance.missing, trend.missing, reason: reason);
          expect(glance.trend.lookedAt, trend.lookedAt, reason: reason);
          said.update(
            trend.missing ?? trend.state,
            (it) => it + 1,
            ifAbsent: () => 1,
          );

          int ago(String day) => daysSince(day, today: now.day);
          final from = trend.from;
          final lately = [
            for (final it in page.values)
              if (ago(it.day) < longDays) it,
          ];
          switch (trend.missing) {
            case Missing.time:
              // "Since ..., with about 3 months it can say more".
              expect(page.isStillNew, isTrue, reason: reason);
              expect(ago(from.first.day), lessThan(longDays), reason: reason);
              expect(page.beganAgain, hasBreak(page.values), reason: reason);
            case Missing.workouts:
              // "At least 6 that can be compared in the last 3 months, over 3
              // weeks, counted again after a break".
              final counted = from.where(lately.contains).toList();
              final counting = having(measuresFor(counted).first, counted);
              expect(
                counting.length < fewestWorkouts ||
                    daysSince(counting.first.day, today: counting.last.day) <
                        fewestDays,
                isTrue,
                reason: reason,
              );
            case Missing.recentWorkouts:
              expect(
                ago(page.values.last.day),
                greaterThanOrEqualTo(breakDays),
              );
            case Missing.steadiness:
              // "In the last 3 months": they are all there.
              expect(
                ago(from.first.day),
                greaterThanOrEqualTo(longDays - daysMissingForFlat),
                reason: reason,
              );
              expect(lately.length, greaterThanOrEqualTo(fewestWorkouts));
            case Missing.sameWay:
              expect(lately.length, greaterThanOrEqualTo(fewestWorkouts));
            case Missing.changedTraining:
              fail('no plan and no order changed: $reason');
            case Missing.direction || Missing.hiddenLoad:
              fail('a squat has kilos: $reason');
            case null:
              expect(trend.line, isNotNull);
          }
          // Whoever has trained for 3 months without a break is never told to
          // wait.
          if (ago(page.values.first.day) >= longDays &&
              !hasBreak(page.values, lastDay: now.day)) {
            expect(page.isStillNew, isFalse, reason: reason);
            expect(trend.missing, isNot(Missing.time), reason: reason);
          }
          // Every length of the chart has a dot.
          for (final span in page.spans) {
            expect(
              having(page.measureIn(span), page.valuesIn(span)),
              isNotEmpty,
              reason: '$reason, $span',
            );
          }
        }
      }
    }
    debugPrint('$said');
    expect(
      said.keys,
      containsAll([
        ...TrendState.values.where((it) => it != TrendState.notEnough),
        Missing.time,
        Missing.workouts,
        Missing.recentWorkouts,
        Missing.steadiness,
      ]),
    );
  });

  test('"no change" does not come and go between two workouts', () {
    // The same numbers every ten days for a year.
    final values = valuesOf([
      for (var day = 0; day <= 360; day += 10) workoutOn(day, [kilos(80, 8)]),
    ], now: onDay(400));
    for (var day = 360; day < 370; day++) {
      final trend = trendOf(values, now: onDay(day), moreIsStronger: true);
      expect(trend.state, TrendState.flat, reason: 'day $day');
    }
  });
}
