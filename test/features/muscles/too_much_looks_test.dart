// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/features/muscles/lighter_week_page.dart';
import 'package:jolokilo/features/muscles/plan_muscles_page.dart';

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
