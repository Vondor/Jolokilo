// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/features/exercises/exercise_page.dart';
import 'package:jolokilo/features/exercises/own_exercise_page.dart';
import 'package:jolokilo/features/exercises/pick_exercise_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'samples.dart';

void main() {
  testLooks(
    'pick_exercise',
    page: PickExercisePage.new,
    services: openServices,
  );
  testLooks(
    'pick_exercise_filter',
    page: PickExercisePage.new,
    services: openServices,
    prepare: (tester) async {
      await tapFirst(tester, find.byType(AppChip));
      // The first row, and take it.
      await tapFirst(tester, find.byType(AppRow));
      await tapFirst(
        tester,
        find.descendant(
          of: find.byType(ExercisePage),
          matching: find.byType(AppButton),
        ),
      );
    },
  );
  testLooks(
    'pick_exercise_nothing',
    page: PickExercisePage.new,
    services: openServices,
    prepare: (tester) async {
      await tester.enterText(find.byType(EditableText), 'zzzz');
      FocusManager.instance.primaryFocus?.unfocus();
      await tapFirst(tester, find.byType(AppChip).at(1));
    },
  );
  testLooks(
    'exercise',
    page: ExercisePage.new,
    argument: 'squat',
    services: (tester) => openServices(
      tester,
      fill: (writer) async {
        await addWorkout(writer, '2025-12-17', 'squat', [set(100000, 8)]);
        await addWorkout(writer, '2025-12-24', 'squat', [
          set(97500, 8),
          set(97500, 7),
        ]);
      },
    ),
  );
  testLooks(
    'exercise_not_checked',
    page: ExercisePage.new,
    argument: const ExerciseToPick(
      'isometric_neck_exercise_sides',
      isPicked: false,
    ),
    services: openServices,
  );
  testLooks(
    'exercise_guess',
    page: ExercisePage.new,
    argument: const ExerciseToPick('front_barbell_squat', isPicked: true),
    services: openServices,
  );
  testLooks(
    'exercise_warning',
    page: ExercisePage.new,
    argument: const ExerciseToPick('neck_press', isPicked: false),
    services: openServices,
  );
  testLooks(
    'exercise_own',
    page: ExercisePage.new,
    argument: ownId,
    services: (tester) => openServices(tester, fill: addOwn),
  );
  testLooks(
    'own_exercise_new',
    page: OwnExercisePage.new,
    muscleTaps: true,
    services: openServices,
    prepare: (tester) => tapFirst(tester, find.byType(AppButton)),
  );
  testLooks(
    'own_exercise_change',
    page: OwnExercisePage.new,
    muscleTaps: true,
    argument: ownId,
    services: (tester) => openServices(
      tester,
      fill: (writer) async {
        await addOwn(writer);
        await addWorkout(writer, '2025-12-24', ownId, [set(40000, 8)]);
      },
    ),
  );
  testLooks(
    'own_exercise_same_name',
    page: OwnExercisePage.new,
    muscleTaps: true,
    argument: ownId,
    services: (tester) => openServices(tester, fill: addOwn),
    prepare: (tester) async {
      await tester.enterText(find.byType(EditableText), 'hip thrust');
      FocusManager.instance.primaryFocus?.unfocus();
      // "Save", not "Move to the bin" above it.
      await tapFirst(
        tester,
        find.byWidgetPredicate((it) => it is AppButton && it.icon == null),
      );
    },
  );
  testLooks(
    'own_exercise_leave',
    page: OwnExercisePage.new,
    muscleTaps: true,
    argument: ownId,
    services: (tester) => openServices(tester, fill: addOwn),
    prepare: (tester) async {
      await tester.enterText(find.byType(EditableText), 'Garage press 2');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
    },
  );
  testLooks(
    'exercise_gone',
    page: ExercisePage.new,
    argument: 'nothing',
    services: openServices,
  );
}
