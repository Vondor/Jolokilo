// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/features/progress/exercise_progress_page.dart';

import '../../support/looks.dart';
import '../body/samples.dart' show openTab;
import 'samples.dart';

void main() {
  testLooks(
    'progress_exercises',
    services: openProgress,
    prepare: (tester) => openTab(tester, 2),
  );
  testLooks(
    'progress_none',
    services: (tester) => openProgress(tester, fill: (_) async {}),
    prepare: (tester) => openTab(tester, 2),
  );
  for (final (name, exercise) in [
    ('progress_stronger', 'squat'),
    ('progress_flat', 'bench_press'),
    ('progress_weaker', 'romanian_deadlift'),
    ('progress_two_workouts', 'leg_curl'),
    ('progress_hidden_load', 'dips'),
    ('progress_own', 'own'),
    ('progress_long_ago', 'plank'),
  ]) {
    testLooks(
      name,
      page: ExerciseProgressPage.new,
      argument: exercise,
      services: openProgress,
    );
  }
  testLooks(
    'progress_years',
    page: ExerciseProgressPage.new,
    argument: 'squat',
    services: (tester) => openProgress(
      tester,
      fill: (writer) => train(writer, 'squat', [
        for (var i = 0; i < 300; i++)
          // A half year without training in the middle.
          if (i < 120 || i > 170) (1400 - i * 14 ~/ 3, 60 + i / 8, 6 + i % 4),
      ], sets: 1),
    ),
    prepare: (tester) async {
      await tester.tap(find.textContaining(RegExp('^(All|Alles|Wszystko)\$')));
    },
  );
  testLooks(
    'progress_one_workout',
    page: ExerciseProgressPage.new,
    argument: 'farmers_walk',
    services: (tester) => openProgress(
      tester,
      fill: (writer) => train(writer, 'farmers_walk', const [
        (0, 0, 45),
      ], kind: ExerciseKind.seconds),
    ),
  );
}
