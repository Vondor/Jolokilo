// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/muscles/set_count.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';
import 'package:jolokilo/l10n/formats.dart';

/// "How much is that?" in `docs/MUSCLE_RULES.md`.
void main() {
  MuscleLevel standard(SetCount count) => SetLimits.standard.levelOf(count);

  test('one week: the levels at their edges', () {
    expect(standard(const SetCount.halves(0)), MuscleLevel.nothing);
    expect(standard(const SetCount.halves(1)), MuscleLevel.little);
    expect(standard(const SetCount.halves(19)), MuscleLevel.little);
    expect(standard(const SetCount.halves(20)), MuscleLevel.enough);
    expect(standard(const SetCount.halves(40)), MuscleLevel.enough);
    expect(standard(const SetCount.halves(41)), MuscleLevel.lot);
  });

  test('two weeks: half a set in both together decides', () {
    expect(standard(const SetCount.halvesInTwoWeeks(1)), MuscleLevel.little);
    expect(standard(const SetCount.halvesInTwoWeeks(39)), MuscleLevel.little);
    expect(standard(const SetCount.halvesInTwoWeeks(40)), MuscleLevel.enough);
    expect(standard(const SetCount.halvesInTwoWeeks(80)), MuscleLevel.enough);
    expect(standard(const SetCount.halvesInTwoWeeks(81)), MuscleLevel.lot);
  });

  test('the screen can write every count exactly', () {
    String german(SetCount count) =>
        const Formats('de').decimal(count.hundredths, decimals: 2);
    expect(german(const SetCount.halves(28)), '14');
    expect(german(const SetCount.halves(21)), '10,5');
    expect(german(const SetCount.halvesInTwoWeeks(3)), '0,75');
    expect(german(const SetCount.halvesInTwoWeeks(81)), '20,25');
    expect(german(const SetCount.halves(0)), '0');
  });

  test('limits of the user: for all muscles, or for one, which wins', () {
    final all = SetLimits.of(enoughFrom: 6, enoughUpTo: 12)!;
    final calves = SetLimits.of(enoughFrom: 3, enoughUpTo: 3)!;
    final limits = MuscleLimits(
      forAll: all,
      forOne: {TrainedMuscle.calves: calves},
    );
    expect(limits.of(TrainedMuscle.chest), all);
    expect(limits.of(TrainedMuscle.calves), calves);
    expect(const MuscleLimits().of(TrainedMuscle.chest), SetLimits.standard);
    expect(calves.levelOf(const SetCount.halves(5)), MuscleLevel.little);
    expect(calves.levelOf(const SetCount.halves(6)), MuscleLevel.enough);
    expect(calves.levelOf(const SetCount.halves(7)), MuscleLevel.lot);
  });

  test('numbers that are no limits give none', () {
    expect(SetLimits.of(enoughFrom: 0, enoughUpTo: 20), isNull);
    expect(SetLimits.of(enoughFrom: -5, enoughUpTo: -1), isNull);
    expect(SetLimits.of(enoughFrom: 11, enoughUpTo: 10), isNull);
    expect(SetLimits.of(enoughFrom: 10, enoughUpTo: 20), SetLimits.standard);
  });
}
