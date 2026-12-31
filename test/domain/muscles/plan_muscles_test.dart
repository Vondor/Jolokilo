// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/day.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/plan_muscles.dart';

import 'samples.dart';

List<PlanWorkout> _on(Map<String, int> setsOnDay) => PlanMuscles(
  Plan(
    id: 'p',
    folderId: null,
    name: 'P',
    position: 0,
    created: DateTime.utc(2020),
  ),
  [
    for (final MapEntry(key: day, value: sets) in setsOnDay.entries)
      (
        workoutId: day,
        started: noon(day),
        muscle: TrainedMuscle.chest,
        role: MuscleRole.main,
        sets: sets,
      ),
  ],
).workouts;

void main() {
  test('a month is the average of its workouts, and none stands for none', () {
    final months = PlanMonth.of(
      _on({'2025-11-02': 3, '2025-11-12': 4, '2025-12-31': 0, '2026-02-01': 5}),
    );
    expect(
      [for (final it in months) (it.day, it.averageOf(TrainedMuscle.chest))],
      [('2025-11-07', 3.5), ('2025-12-31', 0), ('2026-02-01', 5)],
    );
    expect(months[0].isApartFrom(months[1]), isFalse);
    // January has none, although it is only a month from day to day.
    expect(months[1].isApartFrom(months[2]), isTrue);
  });

  test('by month only with many workouts over a long time', () {
    List<PlanWorkout> some(int count, int every) => _on({
      for (var i = 0; i < count; i++) dayAfter('2025-01-01', i * every): 3,
    });
    expect(areShownByMonth(some(60, 4)), isFalse);
    expect(areShownByMonth(some(61, 4)), isTrue);
    expect(areShownByMonth(some(90, 1)), isFalse);
    expect(areShownByMonth([]), isFalse);
  });
}
