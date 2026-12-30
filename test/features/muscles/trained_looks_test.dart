// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/muscles/limits_store.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';
import 'package:jolokilo/features/muscles/limits_page.dart';
import 'package:jolokilo/features/muscles/muscle_page.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'muscles_looks_test.dart' show openMuscles;
import 'sample_split.dart';
import 'sample_training.dart';

void _trained(
  String name,
  Future<void> Function(Writer writer) fill, {
  bool fourteen = false,
}) => testLooks(
  name,
  services: (tester) => openServices(tester, fill: fill, now: () => tuesday),
  prepare: (tester) async {
    await openMuscles(tester);
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppSegments<bool>),
            matching: find.byType(InkWell),
          )
          .last,
    );
    await tester.pumpAndSettle();
    if (!fourteen) return;
    await tester.ensureVisible(find.byType(AppChip).last);
    await tester.tap(find.byType(AppChip).last);
  },
  muscleTaps: true,
);

void _muscle(
  String name,
  TrainedMuscle muscle, {
  TrainedPeriod period = TrainedPeriod.sevenDays,
  SetLimits? limits,
  Future<void> Function(Writer writer) fill = fillTraining,
}) => testLooks(
  name,
  page: () => MusclePage(muscle, period),
  services: (tester) async {
    final services = await openServices(tester, fill: fill, now: () => tuesday);
    if (limits != null) await services.database.setMuscleLimits(limits);
    return services;
  },
);

void main() {
  // Picture 3.3.
  _trained('trained', fillTraining);
  // Without a picture.
  _trained('trained_14_days', fillTraining, fourteen: true);
  _trained('trained_never', fillSplit);
  _trained('trained_pause', (writer) async {
    await fillSplit(writer);
    await logWorkout(writer, daysBefore(20), {'press': 3}, plan: 'push');
  });
  _trained('trained_others', (writer) async {
    await fillSplit(writer);
    await fillOthers(writer);
  });
  _trained('trained_differently', (writer) async {
    await fillSplit(writer, times: const {'push': 3});
    await logWorkout(writer, daysBefore(1), {'press': 22}, plan: 'push');
    await logWorkout(writer, daysBefore(2), {'legs_all': 3}, plan: 'legs');
    await logWorkout(writer, daysBefore(3), {'press': 3}, plan: 'push');
  });

  // Picture 3.4.
  _muscle('muscle', TrainedMuscle.chest);
  // Without a picture.
  _muscle(
    'muscle_14_days',
    TrainedMuscle.triceps,
    period: TrainedPeriod.fourteenDays,
  );
  _muscle('muscle_none', TrainedMuscle.calves);
  _muscle(
    'muscle_own_limits',
    TrainedMuscle.chest,
    limits: SetLimits.of(enoughFrom: 1, enoughUpTo: 13),
  );
  testLooks(
    'muscle_problem',
    page: () => const MusclePage(TrainedMuscle.chest, TrainedPeriod.sevenDays),
  );

  // Picture 3.5.
  testLooks('limits', page: LimitsPage.new, services: openServices);
  // Without a picture.
  testLooks(
    'limits_clash',
    page: LimitsPage.new,
    services: openServices,
    prepare: (tester) async {
      await tester.enterText(find.byType(TextField).first, '25');
      await tester.pumpAndSettle();
    },
  );
  testLooks('limits_problem', page: LimitsPage.new);
}
