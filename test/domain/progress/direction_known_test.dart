// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/progress/direction_known.dart';

KnownExercise _listed(String id, String? equipment, {String name = 'x'}) =>
    KnownExercise(
      id: id,
      names: {'en': name},
      kind: ExerciseKind.weightAndReps,
      muscles: const {},
      checkState: CheckState.values.first,
      equipment: equipment,
    );

void main() {
  test('unknown means not judged', () {
    expect(moreMeansStronger(_listed('squat', 'barbell')), isTrue);
    expect(moreMeansStronger(_listed('squat', null)), isFalse);
    expect(moreMeansStronger(_listed('squat', 'something_new')), isFalse);
    expect(moreMeansStronger(_listed('assisted_dip', 'machine')), isFalse);
    for (final kind in ExerciseKind.values) {
      expect(
        moreMeansStronger(
          KnownExercise.own(id: 'o', name: 'Row', kind: kind, muscles: {}),
        ),
        isFalse,
      );
    }
  });

  test('a carried weight that is not logged means not judged', () {
    for (final id in [
      'farmers_walk',
      'yoke_walk',
      'rickshaw_carry',
      'conans_wheel',
      'plate_pinch',
      'crucifix',
      'standing_olympic_plate_hand_squeeze',
    ]) {
      expect(
        whyDirectionUnknown(_listed(id, 'other')),
        DirectionUnknown.loadNotLogged,
      );
    }
    expect(
      whyDirectionUnknown(_listed('band_pull_apart', 'bands')),
      DirectionUnknown.bandOrHelp,
    );
  });

  test('the whole list: nothing with a band or help is judged', () {
    final list = ExerciseList.parse(File(ExerciseList.asset).readAsStringSync())
        .exercises;
    final left = {
      for (final it in list)
        if (!moreMeansStronger(
          _listed(it.key, it.equipment, name: it.names['en']!),
        ))
          it.key,
    };
    // By name, so that a new exercise of this kind can't slip in.
    final looksLikeHelp = RegExp(
      r'\bbands?\b|assist|\bhelp|counter.?(weight|balance)|gravitron',
      caseSensitive: false,
    );
    for (final it in list) {
      if (looksLikeHelp.hasMatch(it.names['en']!)) {
        expect(left, contains(it.key));
      }
    }
    expect(
      left,
      containsAll([
        'band_assisted_pull_up',
        'reverse_band_bench_press',
        'monster_walk',
        'farmers_walk',
        'standing_olympic_plate_hand_squeeze',
      ]),
    );
    // And no more than those: the basic movements are all judged.
    expect(left.length, lessThan(50));
    expect(list.where((it) => it.isBasic && left.contains(it.key)), isEmpty);
  });
}
