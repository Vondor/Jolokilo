// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/day.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/workout/duration.dart';

/// "About how long" in `docs/WORKOUT_RULES.md`.
void main() {
  PlannedGoals exercise({
    int sets = 4,
    Effort target = const Effort(weightGrams: 80000, reps: 8),
    int rest = 120,
    SetGoals? goals,
  }) {
    final all = goals ?? SetGoals.same(sets, target);
    return (
      row: PlanExercise(
        id: 'pe',
        planId: 'p',
        exerciseId: 'e',
        position: 0,
        sets: all.sets,
        target: all.target,
        restSeconds: rest,
      ),
      goals: all,
    );
  }

  PastLength past(num minutes, {int sets = 4, int planned = 4}) => PastLength(
    length: Duration(seconds: (minutes * 60).round()),
    sets: sets,
    planned: planned,
  );

  test('sets that differ count with their own seconds and repetitions', () {
    // 2 min + 4 min + 5 min + 9 min; the longest one everywhere: 29 min.
    final holds = exercise(
      rest: 0,
      goals: SetGoals.each(const [
        Effort(seconds: 540),
        Effort(seconds: 300),
        Effort(seconds: 240),
      ]),
    );
    expect(holds.row.target.seconds, 540);
    expect(aboutMinutes([holds]), 20);
    // 2 min + 30 × 4 s + 60 × 4 s + 90 × 4 s
    final reps = exercise(
      rest: 0,
      goals: SetGoals.each(const [
        Effort(reps: 30),
        Effort(reps: 60),
        Effort(reps: 90),
      ]),
    );
    expect(aboutMinutes([reps]), 15);
  });

  test('never trained: sets, rests and some time at every exercise', () {
    // 2 min + 4 × 32 s + 3 × 2 min = 10 min 8 s
    expect(aboutMinutes([exercise()]), 10);
    // 2 min + 4 × 32 s + 4 × 2 min, then 2 min + 3 × 60 s + 2 × 60 s = 19:08
    expect(
      aboutMinutes([
        exercise(),
        exercise(sets: 3, target: const Effort(seconds: 60), rest: 60),
      ]),
      20,
    );
    expect(aboutMinutes([exercise(sets: 1, target: const Effort(reps: 1))]), 5);
    expect(aboutMinutes([]), isNull);
  });

  test('trained: the middle of the past ones, for the sets of today', () {
    final plan = [exercise(), exercise()];
    PastLength whole(num minutes) => past(minutes, sets: 8, planned: 8);
    expect(aboutMinutes(plan, past: [whole(40)]), 40);
    expect(aboutMinutes(plan, past: [whole(40), whole(50), whole(110)]), 50);
    expect(aboutMinutes(plan, past: [whole(40), whole(50)]), 45);
    // Half as many sets were done and planned then.
    expect(aboutMinutes(plan, past: [past(20)]), 40);
  });

  test('a workout that says nothing about a whole one is left out', () {
    final usual = aboutMinutes([exercise()]);
    for (final strange in [
      past(3, sets: 1),
      past(0),
      past(7 * 60),
      past(20, sets: 0),
      past(-60),
    ]) {
      expect(aboutMinutes([exercise()], past: [strange]), usual);
    }
  });

  test('minutes never go below zero', () {
    final start = DateTime.utc(2026, 12, 29, 17);
    expect(minutesBetween(start, start.add(const Duration(seconds: 119))), 1);
    expect(minutesBetween(start, start.subtract(const Duration(hours: 1))), 0);
  });

  test('above six hours nobody knows how long the workout was', () {
    final start = DateTime.utc(2026, 12, 29, 17);
    expect(minutesBetween(start, start.add(const Duration(hours: 6))), 360);
    expect(
      minutesBetween(start, start.add(const Duration(hours: 6, seconds: 1))),
      isNull,
    );
  });

  test('days are counted on the calendar', () {
    expect(daysSince('2026-12-29', today: '2026-12-29'), 0);
    expect(daysSince('2026-12-31', today: '2027-01-01'), 1);
    expect(daysSince('2028-02-28', today: '2028-03-01'), 2);
    expect(daysSince('2026-12-30', today: '2026-12-29'), -1);
    // Around both changes of the clock in Europe.
    expect(daysSince('2027-03-27', today: '2027-03-29'), 2);
    expect(daysSince('2026-10-24', today: '2026-10-26'), 2);
  });
}
