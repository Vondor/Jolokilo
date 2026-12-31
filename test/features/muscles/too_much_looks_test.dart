// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/features/muscles/lighter_week_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/features/muscles/plan_muscles_page.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'plan_muscles_samples.dart';
import 'sample_split.dart';
import 'sample_training.dart';
import 'too_much_samples.dart';

void main() {
  // Picture 3.6.
  testLooks(
    'too_much',
    services: withTooMuch,
    prepare: openTrained,
    muscleTaps: true,
  );
  // Without a picture.
  testLooks(
    'too_much_lighter_week_on',
    services: inLighterWeek,
    prepare: openTrained,
    muscleTaps: true,
  );
  testLooks(
    'lighter_week',
    services: withTooMuch,
    page: () => const LighterWeekPage(TrainedMuscle.chest),
  );
  testLooks(
    'lighter_week_no_plan',
    services: inLighterWeek,
    page: () => const LighterWeekPage(TrainedMuscle.calves),
  );
  testLooks(
    'plan_muscles',
    services: (tester) =>
        openServices(tester, fill: fillPlanHistory, now: () => tuesday),
    page: () => const PlanMusclesPage('push'),
  );
  testLooks(
    'plan_muscles_years',
    services: (tester) =>
        openServices(tester, fill: fillYearsOfPlan, now: () => tuesday),
    page: () => const PlanMusclesPage('push'),
    prepare: (tester) async {
      final all = find.byType(AppChip).at(2);
      await tester.ensureVisible(all);
      await tester.pumpAndSettle();
      await tester.tap(all);
      await lookAt(tester);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
      await lookAt(tester);
    },
  );
  testLooks(
    'plan_muscles_none',
    services: (tester) =>
        openServices(tester, fill: fillSplit, now: () => tuesday),
    page: () => const PlanMusclesPage('push'),
  );
  testLooks(
    'plan_muscles_gone',
    services: (tester) =>
        openServices(tester, fill: fillSplit, now: () => tuesday),
    page: () => const PlanMusclesPage('erased'),
  );
}
