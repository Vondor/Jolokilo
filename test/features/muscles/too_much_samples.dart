// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/domain/progress/too_much.dart';
import 'package:jolokilo/features/muscles/too_much_box.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../progress/samples.dart';
import '../progress/try_samples.dart';
import 'muscles_looks_test.dart' show openMuscles;

/// Picture 3.6: the bench press falls with 24 sets a week for the chest.
Future<void> fillTooMuch(Writer writer) async {
  await train(writer, 'bench_press', falling);
  // The rest up to 24 sets in each of the last weeks.
  await train(writer, 'incline_press', const [
    (24, 50, 8), (17, 50, 8), (10, 50, 8), (3, 50, 8), //
  ], sets: 16);
  // As a workout copies them at its start.
  await writer.run(
    'INSERT INTO workout_exercise_muscle (workout_exercise_id, muscle, role) '
    'SELECT e.id, m.muscle, m.role FROM workout_exercise e '
    'JOIN exercise_muscle m ON m.exercise_id = e.exercise_id',
    const [],
  );
  await addPlan(writer, 'Push');
  await addPlan(
    writer,
    'Push',
    exercise: 'incline_press',
    sets: 3,
    position: 1,
    isNew: false,
  );
}

Future<void> openTrained(WidgetTester tester) async {
  await openMuscles(tester);
  await tester.tap(
    find
        .descendant(
          of: find.byType(AppSegments<bool>),
          matching: find.byType(InkWell),
        )
        .last,
  );
  await lookAt(tester);
}

Future<AppServices> withTooMuch(WidgetTester tester) =>
    openProgress(tester, fill: fillTooMuch);

Future<AppServices> inLighterWeek(WidgetTester tester) async {
  final services = await withTooMuch(tester);
  await services.tooMuch.answer(TrainedMuscle.chest, answerLighterWeek);
  return services;
}
