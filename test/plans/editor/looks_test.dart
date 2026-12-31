// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/plans/change_plan_page.dart';
import 'package:jolokilo/features/plans/new_plan_page.dart';
import 'package:jolokilo/features/plans/plan_exercise_page.dart';
import 'package:jolokilo/features/plans/plan_page.dart';
import 'package:jolokilo/widgets/app_row.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'samples.dart';

Future<AppServices> _filled(WidgetTester tester) =>
    openServices(tester, fill: fillEditorPlans);

/// With an exercise nobody checked, so that the page says so.
Future<AppServices> _notChecked(WidgetTester tester) => openServices(
  tester,
  fill: (writer) async {
    await fillEditorPlans(writer);
    await writer.add(
      PlanExercises.table,
      const PlanExercise(
        id: 'empty_leg_raise',
        planId: 'empty',
        exerciseId: 'leg_raise',
        position: 0,
        sets: 3,
        target: Effort(reps: 12),
        restSeconds: 60,
      ),
    );
  },
);

/// "Push" with a pyramid and with sets that differ in one number only, and
/// "kinds" with long ones.
Future<AppServices> _different(WidgetTester tester) => openServices(
  tester,
  fill: (writer) async {
    await fillEditorPlans(writer);
    await fillDifferentSets(writer);
  },
);

void main() {
  // Pictures 1.2, 1.5, 1.7 and 1.8.
  testLooks('plan_new', page: NewPlanPage.new, services: openServices);
  testLooks('plan', page: PlanPage.new, argument: 'push', services: _filled);
  testLooks(
    'plan_change',
    page: ChangePlanPage.new,
    argument: 'push',
    services: _filled,
  );
  testLooks(
    'plan_exercise',
    page: PlanExercisePage.new,
    argument: 'push_bench_press',
    services: _filled,
  );

  // Without a picture.
  testLooks(
    'plan_sets_differ',
    page: PlanPage.new,
    argument: 'push',
    services: _different,
  );
  testLooks(
    'plan_sets_differ_long',
    page: PlanPage.new,
    argument: 'kinds',
    services: _different,
  );
  testLooks(
    'plan_exercise_each',
    page: PlanExercisePage.new,
    argument: 'push_bench_press',
    services: _different,
  );
  testLooks(
    'plan_exercise_each_seconds',
    page: PlanExercisePage.new,
    argument: 'kinds_plank',
    services: _different,
  );
  testLooks(
    'plan_exercise_each_off',
    page: PlanExercisePage.new,
    argument: 'push_bench_press',
    services: _different,
    prepare: (tester) async {
      await tester.tap(find.byType(AppSwitchRow).first);
      await tester.pumpAndSettle();
    },
  );
  testLooks(
    'plan_empty',
    page: PlanPage.new,
    argument: 'empty',
    services: _filled,
  );
  testLooks(
    'plan_long_names',
    page: PlanPage.new,
    argument: 'kinds',
    services: _filled,
  );
  testLooks(
    'plan_not_checked',
    page: PlanPage.new,
    argument: 'empty',
    services: _notChecked,
  );
  testLooks(
    'plan_change_long_names',
    page: ChangePlanPage.new,
    argument: 'kinds',
    services: _filled,
  );
  testLooks(
    'plan_exercise_long_name',
    page: PlanExercisePage.new,
    argument: 'kinds_own',
    services: _filled,
  );
  testLooks(
    'plan_exercise_seconds',
    page: PlanExercisePage.new,
    argument: 'kinds_plank',
    services: _filled,
  );
  testLooks(
    'plan_exercise_no_weight',
    page: PlanExercisePage.new,
    argument: 'full_side_raise',
    services: _filled,
  );
}
