// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/features/cardio/cardio_page.dart';
import 'package:jolokilo/features/history/history_page.dart';
import 'package:jolokilo/features/history/past_workout_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'samples.dart';

void main() {
  testLooks('first_start', services: openServices);
  testLooks('home', services: (tester) async => (await openSplit(tester)).$1);
  testLooks(
    'home_new',
    services: (tester) async => (await openSplit(tester, past: false)).$1,
  );
  testLooks(
    'home_unfinished',
    services: (tester) async {
      final (services, clock) = await openSplit(tester);
      await leaveUnfinished(services, clock);
      return services;
    },
  );
  testLooks(
    'home_warmed_up',
    services: (tester) async {
      final (services, _) = await openSplit(tester);
      await startPlan(services, 'legs');
      await services.workouts.next(0, kilos(40, 10));
      return services;
    },
  );
  testLooks(
    'home_long_names',
    services: (tester) async {
      final (services, _) = await openSplit(
        tester,
        folder: 'Oberkörperschwerpunktwochenende im Winter',
      );
      await PlanStore(services.database)
          .renamePlan('legs', 'Beinpresse und Kreuzhebevariationen');
      return services;
    },
  );
  testLooks(
    'home_folder_empty',
    services: (tester) async {
      final services = await openServices(tester);
      await PlanStore(services.database).addFolder('Winter', current: true);
      return services;
    },
  );
  testLooks(
    'home_folder_archived',
    services: (tester) async {
      final services = await openServices(tester, fill: addSplit);
      final plans = PlanStore(services.database);
      for (final id in ['push', 'pull', 'legs']) {
        await plans.archivePlan(id);
      }
      return services;
    },
  );
  testLooks(
    'cardio',
    page: () => const CardioPage(),
    services: (tester) async => (await openSplit(tester)).$1,
  );
  testLooks(
    'cardio_first',
    page: () => const CardioPage(),
    services: openServices,
  );
  testLooks(
    'cardio_change',
    services: (tester) async => (await openSplit(tester)).$1,
    prepare: (tester) async {
      AppRoute.history
          .open<void>(tester.element(find.byType(Scaffold).first))
          .ignore();
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('35 min'));
    },
  );
  testLooks(
    'history',
    page: () => const HistoryPage(),
    services: (tester) async => (await openSplit(tester)).$1,
  );
  testLooks(
    'history_none',
    page: () => const HistoryPage(),
    services: openServices,
  );
  testLooks(
    'past_workout',
    services: (tester) async {
      final (services, _) = await openSplit(tester);
      _push = await pushWithNotes(services);
      return services;
    },
    prepare: (tester) =>
        openPage(tester, const PastWorkoutPage(), argument: _push),
  );
}

late String _push;
