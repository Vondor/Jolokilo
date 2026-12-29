// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'samples.dart';

/// Opens the workout of [plan], after [before] was done in it.
void _looks(
  String name, {
  required String plan,
  bool past = true,
  Future<void> Function(AppServices services, Clock clock)? before,
  Future<void> Function(WidgetTester tester)? after,
}) {
  testLooks(
    name,
    services: (tester) async {
      final (services, clock) = await openWorkouts(tester, past: past);
      await startPlan(services, plan);
      await before?.call(services, clock);
      return services;
    },
    prepare: (tester) async {
      final page = tester.element(find.byType(Scaffold).first);
      startWorkout(page, plan).ignore();
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsOneWidget);
      await after?.call(tester);
    },
  );
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// The buttons at the bottom, whatever the language.
Finder _button(int index) => find
    .descendant(of: find.byType(WorkoutPage), matching: find.byType(TextButton))
    .at(index);

Finder _icon(AppIcons icon) =>
    find.byWidgetPredicate((it) => it is AppIcon && it.icon == icon);

Future<void> _bench(AppServices services, Clock clock, int sets) async {
  for (var i = 0; i < sets; i++) {
    await services.workouts.next(0, kilos(i == 0 ? 80 : 82.5, i == 3 ? 7 : 8));
    clock.forward(seconds: 36);
  }
}

void main() {
  _looks(
    'workout',
    plan: 'push',
    before: (services, clock) => _bench(services, clock, 1),
  );
  _looks('workout_first_set', plan: 'legs');
  _looks(
    'workout_warming_up',
    plan: 'legs',
    before: (services, _) => services.workouts.next(0, kilos(40, 10)),
  );
  _looks('workout_first_time', plan: 'home', past: false);
  _looks(
    'workout_without_kilos',
    plan: 'home',
    past: false,
    before: (services, _) async {
      await services.workouts.next(1, const Effort(reps: 10));
    },
  );
  _looks(
    'workout_all_sets_done',
    plan: 'push',
    before: (services, clock) => _bench(services, clock, 4),
  );
  _looks(
    'workout_finish_now',
    plan: 'push',
    before: (services, clock) => _bench(services, clock, 2),
    after: (tester) => _tap(tester, _icon(AppIcons.close)),
  );
  _looks(
    'workout_which_exercise',
    plan: 'push',
    before: (services, clock) => _bench(services, clock, 2),
    after: (tester) => _tap(tester, _button(1)),
  );
  _looks(
    'workout_change_numbers',
    plan: 'push',
    before: (services, clock) => _bench(services, clock, 1),
    after: (tester) async {
      final page = tester.element(find.byType(WorkoutPage));
      final label = AppLocalizations.of(page).workoutChangeNumbers;
      await tester.scrollUntilVisible(find.text(label), 200);
      await _tap(tester, find.text(label));
    },
  );
  _looks(
    'workout_correct_set',
    plan: 'push',
    before: (services, clock) => _bench(services, clock, 1),
    after: (tester) => _tap(tester, _icon(AppIcons.check).first),
  );
  _looks(
    'workout_set_removed',
    plan: 'push',
    before: (services, clock) => _bench(services, clock, 2),
    after: (tester) async {
      await _tap(tester, _icon(AppIcons.check).last);
      await _tap(tester, _icon(AppIcons.bin));
    },
  );
  testLooks(
    'workout_done',
    services: (tester) async {
      final (services, clock) = await openWorkouts(tester);
      final view = await startPlan(services, 'push');
      await _bench(services, clock, 4);
      for (var i = 0; i < 3; i++) {
        await services.workouts.next(3, kilos(10, i == 0 ? 14 : 12));
      }
      clock.forward(minutes: 55);
      await services.workouts.finish(view.workout.id);
      return services;
    },
    prepare: (tester) async {
      final page = tester.element(find.byType(Scaffold).first);
      final past = await page.services.workouts.past(limit: 1);
      if (!page.mounted) return;
      AppRoute.workoutDone
          .open<void>(page, argument: past.single.workout.id)
          .ignore();
      await tester.pumpAndSettle();
    },
  );
}
