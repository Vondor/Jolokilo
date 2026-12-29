// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/bin/bin_page.dart';
import 'package:jolokilo/features/more/more_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import '../exercises/samples.dart' show addOwn, ownId;
import 'samples.dart';

void main() {
  testLooks(
    'bin',
    page: BinPage.new,
    services: (tester) async => (await openBin(tester)).$1,
  );
  testLooks('bin_empty', page: BinPage.new, services: openServices);
  testLooks(
    'bin_question',
    page: BinPage.new,
    services: (tester) async => (await openBin(tester)).$1,
    prepare: (tester) async {
      // With large text the button is below the list.
      await tester.fling(
        find.byType(CustomScrollView).last,
        const Offset(0, -3000),
        5000,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppButton).last);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
    },
  );
  testLooks(
    'bin_sets',
    page: BinPage.new,
    services: (tester) async => (await openBin(tester)).$1,
    prepare: (tester) async {
      final row = find.byWidgetPredicate(
        (it) => it is AppRow && it.onTap != null,
      );
      await tester.scrollUntilVisible(row, 100);
      await tester.tap(row);
      await tester.pumpAndSettle();
    },
  );
  // Names nobody thought of, and an exercise that two plans still have.
  testLooks(
    'bin_long_names',
    page: BinPage.new,
    services: (tester) async {
      final (services, clock) = await openSplit(tester);
      final plans = PlanStore(services.database, now: clock.call);
      await services.database.write((writer) async {
        await addOwn(writer, name: 'Kabelzugüberkreuzbewegung im Sitzen');
        for (final (index, plan) in ['pull', 'legs'].indexed) {
          await writer.add(
            PlanExercises.table,
            PlanExercise(
              id: 'own $index',
              planId: plan,
              exerciseId: ownId,
              position: 9,
              sets: 3,
              target: kilos(20, 10),
              restSeconds: 60,
            ),
          );
        }
      });
      await plans.renamePlan('legs', 'Beinpresse und Kreuzhebevariationen');
      await plans.renamePlan('push', 'Oberkörperschwerpunktwochenende');
      await services.database.binOwnExercise(ownId, now: clock.now.utc);
      await plans.binPlan('push');
      return services;
    },
  );
  testLooks(
    'more_bin',
    page: MorePage.new,
    services: (tester) async => (await openBin(tester)).$1,
  );
}
