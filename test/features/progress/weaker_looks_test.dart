// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/progress/careful_store.dart';
import 'package:jolokilo/domain/progress/careful.dart';
import 'package:jolokilo/features/progress/exercise_progress_page.dart';
import 'package:jolokilo/features/progress/getting_weaker_page.dart';
import 'package:jolokilo/features/progress/pain_page.dart';
import 'package:jolokilo/features/workout/workout_done_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'samples.dart';
import 'try_samples.dart';

const _rdl = 'romanian_deadlift';

Future<void> _fill(Writer writer) async {
  await train(writer, _rdl, falling);
  await train(writer, 'squat', rising);
  await train(writer, 'bench_press', flat);
  await addPlan(writer, 'Pull', exercise: _rdl);
}

Future<AppServices> Function(WidgetTester tester) _with(
  List<BodyRegion> regions,
) => (tester) async {
  final services = await openProgress(tester, fill: _fill);
  final store = CarefulStore(services.database, now: services.now);
  for (final it in regions) {
    await store.careFor(it, exerciseId: _rdl);
  }
  return services;
};

void main() {
  testLooks(
    'weaker_why',
    page: GettingWeakerPage.new,
    argument: _rdl,
    services: _with(const []),
  );
  testLooks(
    'weaker_question',
    page: WorkoutDonePage.new,
    argument: '$_rdl.13',
    services: _with(const []),
  );
  testLooks(
    'weaker_page',
    page: ExerciseProgressPage.new,
    argument: _rdl,
    services: _with(const []),
    prepare: (tester) => tester.scrollUntilVisible(
      find.textContaining(RegExp('know why|warum|dlaczego')),
      200,
      scrollable: find.byType(Scrollable).last,
    ),
  );
  testLooks(
    'pain_first',
    page: PainPage.new,
    argument: _rdl,
    services: _with(const []),
  );
  testLooks(
    'pain_back',
    page: PainPage.new,
    argument: _rdl,
    services: _with(const [BodyRegion.lowerBack]),
  );
  testLooks(
    'pain_several',
    page: PainPage.new,
    services: _with(const [BodyRegion.lowerBack, BodyRegion.shoulder]),
  );
  testLooks(
    'pain_careful',
    page: ExerciseProgressPage.new,
    argument: _rdl,
    services: _with(const [BodyRegion.lowerBack]),
    prepare: (tester) => tester.scrollUntilVisible(
      find.textContaining(RegExp('Lower back|Unterer|Dolne')),
      200,
      scrollable: find.byType(Scrollable).last,
    ),
  );
}
