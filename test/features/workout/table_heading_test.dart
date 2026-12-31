// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/features/workout/parts/sets_table.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';

import '../../support/looks.dart';
import 'goal_samples.dart';
import 'samples.dart';

/// The headings above the sets on narrow phones with a slightly larger text,
/// where they hardly have room beside each other.
void main() {
  for (final differ in [true, false]) {
    testWidgets('headings stay whole, goals differ: $differ', (tester) async {
      setPhone(tester);
      final (services, clock) = differ
          ? await openPyramid(tester)
          : await openWorkouts(tester);
      final plan = differ ? 'pyramid' : 'push';
      await startPlan(services, plan);
      // With the same goal in every set, the table comes with the first one.
      await services.workouts.next(0, differ ? kilos(40, 12) : kilos(80, 8));
      clock.forward(minutes: 5);
      for (final language in languages) {
        for (final width in [320.0, 340.0, 360.0, 390.0]) {
          for (final scale in [1.0, 1.1, 1.2, 1.3, 1.4]) {
            setPhone(
              tester,
              size: Size(width, 780),
              language: language,
              textScale: scale,
            );
            await startApp(tester, services: services);
            final page = tester.element(find.byType(TabsPage));
            startWorkout(page, plan).ignore();
            await lookAt(tester);
            expect(find.byType(SetsTable), findsOneWidget);
            expectNothingCutOff(tester);
            final today = AppLocalizations.of(page).workoutToday;
            if (width >= 390 && scale == 1) {
              expect(find.text(today), findsOneWidget);
            }
          }
        }
      }
    });
  }
}
