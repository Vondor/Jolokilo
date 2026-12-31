// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/features/workout/change_set_page.dart';
import 'package:jolokilo/features/workout/rest/rest_page.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'goal_samples.dart';
import 'samples.dart';

/// Opens the workout with a goal for each set, after [before] was done in it.
void _looks(
  String name, {
  bool past = true,
  Size size = pictureSize,
  Future<void> Function(AppServices services, Clock clock)? before,
  Future<void> Function(WidgetTester tester)? after,
}) => testLooks(
  name,
  size: size,
  services: (tester) async {
    final (services, clock) = await openPyramid(tester, past: past);
    await startPlan(services, 'pyramid');
    await before?.call(services, clock);
    return services;
  },
  prepare: (tester) async {
    final page = tester.element(find.byType(Scaffold).first);
    startWorkout(page, 'pyramid').ignore();
    await lookAt(tester);
    expect(find.byType(WorkoutPage), findsOneWidget);
    await after?.call(tester);
  },
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 200);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// The first set as planned.
Future<void> _first(AppServices services, Clock clock) async {
  await services.workouts.next(0, kilos(40, 12));
  clock.forward(seconds: 36);
}

/// Four sets with long numbers, on the narrowest phone.
Future<void> _squat(AppServices services, Clock clock) async {
  final view = (await services.workouts.running())!;
  await services.workouts.openExercise(view.exercises[1].exercise.id);
  await services.workouts.next(1, kilos(60, 5));
  await services.workouts.next(1, kilos(102.5, 7));
  clock.forward(minutes: 3);
}

void main() {
  _looks('workout_goals', before: _first);
  _looks('workout_goals_first_time', past: false);
  _looks('workout_goals_narrow', size: const Size(320, 640), before: _squat);
  _looks(
    'workout_goals_change',
    before: _first,
    after: (tester) async {
      final page = tester.element(find.byType(WorkoutPage));
      final texts = AppLocalizations.of(page);
      await _tap(tester, find.text(texts.workoutChangeNumbers));
      expect(find.byType(ChangeSetPage), findsOneWidget);
    },
  );
  _looks(
    'rest_goals',
    past: false,
    before: (services, clock) async {
      await services.workouts.next(0, kilos(42.5, 12));
      clock.forward(seconds: 36);
    },
    after: (tester) async {
      final page = tester.element(find.byType(WorkoutPage));
      final texts = AppLocalizations.of(page);
      await _tap(tester, find.text(texts.workoutRest));
      expect(find.byType(RestPage), findsOneWidget);
    },
  );
}
