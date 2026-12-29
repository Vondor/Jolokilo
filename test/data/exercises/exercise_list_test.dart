// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/pictures/muscle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExerciseList list;
  setUpAll(
    () async => list = ExerciseList.parse(
      await rootBundle.loadString(ExerciseList.asset),
    ),
  );

  test('the app ships the list and can read all of it', () {
    expect(list.exercises.length, greaterThan(700));
    for (final exercise in list.exercises) {
      expect(exercise.key, matches(RegExp(r'^[a-z0-9_]+$')));
      expect(exercise.nameIn('en'), isNotEmpty);
      expect(exercise.muscles.values, contains(MuscleRole.main));
      expect(
        exercise.variationOf == null ||
            list.byKey[exercise.variationOf]!.isBasic,
        isTrue,
      );
    }
  });

  test('basic movements have a name in every language of the app', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final exercise in list.exercises.where((it) => it.isBasic)) {
        expect(exercise.isNamedIn(locale.languageCode), isTrue);
      }
    }
    expect(list.byKey['bench_press']!.nameIn('de'), 'Bankdrücken');
  });

  test('a name that is only there in English says so', () {
    final exercise = list.byKey['sit_up']!;
    expect(exercise.nameIn('pl'), 'Sit-Up');
    expect(exercise.isNamedIn('pl'), isFalse);
  });

  test('exactly the areas of the body picture are counted', () {
    expect(
      {
        for (final it in TrainedMuscle.values)
          if (it.isCounted) it.name,
      },
      {for (final it in Muscle.values) it.name},
    );
    // Stored all the same.
    expect(
      list.byKey['thigh_abductor']!.muscles[TrainedMuscle.outerHips],
      MuscleRole.main,
    );
  });

  test('a list that is not right is refused', () {
    const good =
        '{"key": "a", "names": {"en": "A"}, "kind": "reps", "equipment": "other", '
        '"check": "guess", "muscles": {"abs": "main"}}';
    expect(ExerciseList.parse('{"exercises": [$good]}').byKey.keys, ['a']);
    for (final bad in [
      '$good, $good',
      good.replaceAll('"reps"', '"miles"'),
      good.replaceAll('"abs"', '"tail"'),
    ]) {
      expect(
        () => ExerciseList.parse('{"exercises": [$bad]}'),
        throwsFormatException,
      );
    }
  });
}
