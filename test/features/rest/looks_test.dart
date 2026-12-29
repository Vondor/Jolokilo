// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/features/workout/rest/rest_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../workout/samples.dart';
import 'samples.dart';

/// The rest after [sets] sets of bench press, 36 seconds later.
void _looks(
  String name, {
  int sets = 2,
  PretendedSignal Function()? signal,
  Future<void> Function(WidgetTester tester)? prepare,
}) {
  testLooks(
    name,
    services: (tester) async {
      final (services, clock) = await openWorkouts(
        tester,
        restSignal: signal?.call(),
      );
      await startPlan(services, 'push');
      for (var i = 0; i < sets; i++) {
        clock.forward(minutes: 3);
        await services.workouts.next(0, kilos(80, 8));
      }
      clock.forward(seconds: 36);
      return services;
    },
    prepare: (tester) async {
      final page = tester.element(find.byType(Scaffold).first);
      final workout = await page.services.workouts.running();
      if (!page.mounted) return;
      AppRoute.rest.open<void>(page, argument: workout!.workout.id).ignore();
      await tester.pumpAndSettle();
      expect(find.byType(RestPage), findsOneWidget);
      await prepare?.call(tester);
    },
  );
}

void main() {
  _looks('rest');
  _looks('rest_other_exercise', sets: 4);
  testLooks(
    'rest_over',
    services: (tester) async {
      final (services, clock) = await openWorkouts(tester);
      await startPlan(services, 'push');
      await services.workouts.next(0, kilos(80, 8));
      clock.forward(minutes: 2);
      return services;
    },
    prepare: (tester) async {
      final page = tester.element(find.byType(Scaffold).first);
      final workout = await page.services.workouts.running();
      if (!page.mounted) return;
      AppRoute.rest.open<void>(page, argument: workout!.workout.id).ignore();
      await tester.pumpAndSettle();
    },
  );

  // N15, N16 and what the app says after a no.
  _looks(
    'rest_ask_signal',
    signal: () =>
        PretendedSignal(notifications: false, exact: false, canAsk: true),
  );
  _looks('rest_ask_on_time', signal: () => PretendedSignal(exact: false));
  _looks(
    'rest_keep_screen_on',
    signal: () => PretendedSignal(exact: false),
    prepare: (tester) async {
      final no = find.byType(TextButton).last;
      await tester.ensureVisible(no);
      await tester.pumpAndSettle();
      await tester.tap(no);
    },
  );
}
