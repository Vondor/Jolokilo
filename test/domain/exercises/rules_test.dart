// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/exercises/muscle_choice.dart';
import 'package:jolokilo/domain/exercises/results.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

DoneSet _set(String workout, int day, Effort done) => (
  done: done,
  workoutId: workout,
  workoutStarted: Moment(DateTime.utc(2026, 12, day), offsetMinutes: 60),
);

void main() {
  test('tapping goes main, helping, light, off and round again', () {
    MuscleRole? role;
    final seen = [for (var i = 0; i < 5; i++) role = roleAfterTap(role)];
    expect(seen, [...MuscleRole.values, null, MuscleRole.main]);
  });

  test('the groups have every muscle once', () {
    final all = [for (final it in BodyPartGroup.values) ...it.muscles];
    expect(all, unorderedEquals(TrainedMuscle.values));
  });

  test('best is the most weight, then the most repetitions; latest is the '
      'best of the last workout', () {
    expect(resultsSoFar([]), isNull);
    final results = resultsSoFar([
      _set('b', 20, const Effort(weightGrams: 95000, reps: 5)),
      _set('b', 20, const Effort(weightGrams: 95000, reps: 8)),
      _set('a', 10, const Effort(weightGrams: 100000, reps: 3)),
      _set('a', 10, const Effort(weightGrams: 100000, reps: 4)),
      _set('a', 10, const Effort(weightGrams: 60000, reps: 20)),
    ])!;
    expect((results.best.weightGrams, results.best.reps), (100000, 4));
    expect((results.latest.weightGrams, results.latest.reps), (95000, 8));
    expect(results.latestStarted.day, '2026-12-20');
  });

  test('without weight, repetitions or seconds decide', () {
    expect(
      compareEfforts(const Effort(reps: 12), const Effort(reps: 9)),
      isNegative,
    );
    expect(
      compareEfforts(const Effort(seconds: 40), const Effort(seconds: 60)),
      isPositive,
    );
  });
}
