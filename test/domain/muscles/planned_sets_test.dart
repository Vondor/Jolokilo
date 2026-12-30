// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/muscle_balance.dart';
import 'package:jolokilo/domain/muscles/planned_sets.dart';
import 'package:jolokilo/domain/muscles/set_count.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';

import 'samples.dart';

/// "Planned" in `docs/MUSCLE_RULES.md`.
void main() {
  Map<TrainedMuscle, SetCount> some(MuscleBalance balance) => {
    for (final it in balance.muscles.values)
      if (!it.perWeek.isNone) it.muscle: it.perWeek,
  };

  test('each plan as often as the user set', () {
    final balance = plannedBalance(folder, [
      plan('push', [(bench, 4), (incline, 3)], times: 2),
      plan('legs', [(squat, 5)]),
      plan('chest', [(bench, 1)]),
    ]);
    expect(some(balance), {
      // 2 × (4 + 3) + 1
      TrainedMuscle.chest: const SetCount.halves(30),
      // 2 × (4 + 3) halves + 1 half
      TrainedMuscle.frontShoulders: const SetCount.halves(15),
      // 2 × 4 halves + 1 half
      TrainedMuscle.triceps: const SetCount.halves(9),
      TrainedMuscle.frontThighs: const SetCount.halves(10),
      TrainedMuscle.lowerBack: const SetCount.halves(5),
    });
    final [first, second] = balance.muscles[TrainedMuscle.chest]!.from;
    expect(first.exercise.nameIn('en'), 'The bench');
    expect(first.perWeek, const SetCount.halves(18));
    expect((first.sets, first.workouts), (9, 3));
    expect(second.exercise.exerciseId, 'incline');
    expect((second.sets, second.workouts), (6, 2));
    final triceps = balance.muscles[TrainedMuscle.triceps]!.from.single;
    expect(triceps.perWeek, const SetCount.halves(9));
    expect(triceps.sets, 9, reason: 'a set done is one set, also if it helps');
  });

  test('every muscle of the picture is there, the others are not', () {
    final balance = plannedBalance(folder, [
      plan('a', [(ownCurl, 3), (squat, 3)]),
    ]);
    expect(balance.muscles, hasLength(17));
    expect(balance.muscles.keys, isNot(contains(TrainedMuscle.neck)));
    expect(some(balance).keys, [
      TrainedMuscle.biceps,
      TrainedMuscle.lowerBack,
      TrainedMuscle.frontThighs,
    ]);
    // Only lightly used, so not trained.
    expect(balance.muscles[TrainedMuscle.calves]!.from, isEmpty);
    expect(
      balance.withLevel(MuscleLevel.nothing, const MuscleLimits()),
      hasLength(14),
    );
  });

  test('other folders, the archive and the bin do not count', () {
    final others = [
      plan('other', [(bench, 3)], folderId: 'g'),
      plan('none', [(bench, 3)], folderId: null),
      plan('archive', [(bench, 3)], isArchived: true),
      plan('bin', [(bench, 3)], isDeleted: true),
      plan('never', [(incline, 3)], times: 0),
      plan('empty', []),
    ];
    final balance = plannedBalance(folder, others);
    expect(balance.isEmpty, isTrue);
    expect(balance.notChecked, isEmpty);
    final binned = Folder(
      id: 'f',
      name: 'Split',
      position: 0,
      deletion: aDeletion,
    );
    expect(
      plannedBalance(binned, [
        plan('a', [(bench, 3)]),
      ]).isEmpty,
      isTrue,
    );
  });

  test('exercises that are not checked are named once', () {
    final balance = plannedBalance(folder, [
      plan('a', [(incline, 3), (bench, 3), (incline, 1)], times: 2),
      plan('b', [(incline, 3), (squat, 3), (ownCurl, 3)]),
    ]);
    expect(balance.notChecked.map((it) => it.exerciseId), ['incline']);
    final [first, second] = balance.muscles[TrainedMuscle.chest]!.from;
    expect((first.isNotChecked, second.isNotChecked), (true, false));
    // Twice in one plan is still one workout: 2 × "a" and 1 × "b".
    expect((first.sets, first.workouts), (11, 3));
  });
}
