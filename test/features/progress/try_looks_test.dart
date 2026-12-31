// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/progress/questions.dart';
import 'package:jolokilo/features/progress/exercise_progress_page.dart';
import 'package:jolokilo/features/progress/no_change_page.dart';
import 'package:jolokilo/features/progress/test_result_page.dart';
import 'package:jolokilo/features/workout/workout_done_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'samples.dart';
import 'try_samples.dart';

const _bench = 'bench_press';

Future<AppServices> Function(WidgetTester tester) _with(
  Future<void> Function(Writer writer) fill,
) =>
    (tester) => openProgress(tester, fill: fill);

/// Scrolls to the button and taps it.
Future<void> _somethingElse(WidgetTester tester) async {
  final other = find.textContaining(
    RegExp('something else|anderes|coś innego'),
  );
  await tester.scrollUntilVisible(
    other,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.ensureVisible(other);
  await tester.pumpAndSettle();
  await tester.tap(other);
  await tester.pumpAndSettle();
}

void main() {
  testLooks(
    'try_sets_differ',
    page: ExerciseProgressPage.new,
    argument: _bench,
    services: _with((writer) async {
      await train(writer, _bench, flat);
      await addPlan(writer, 'Push');
      await writer.setGoals(
        'Push $_bench',
        SetGoals.each(const [
          Effort(weightGrams: 60000, reps: 12),
          Effort(weightGrams: 80000, reps: 8),
        ]),
      );
    }),
    prepare: (tester) async {
      final line = find.textContaining(
        RegExp('sets are different|Sätze hier verschieden|ćwiczenia są różne'),
      );
      await tester.scrollUntilVisible(
        line,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.textContaining(RegExp('What can I try|Was kann ich|Czego mogę')),
        findsNothing,
      );
    },
  );
  testLooks(
    'try_no_change',
    page: NoChangePage.new,
    argument: _bench,
    services: _with((writer) async {
      await train(writer, _bench, flat);
      await addPlan(writer, 'Push');
    }),
  );
  testLooks(
    'try_plan_says_less',
    page: NoChangePage.new,
    argument: _bench,
    services: _with((writer) async {
      await addPlan(
        writer,
        'Push',
        target: const Effort(weightGrams: 60000, reps: 10),
      );
      await train(writer, _bench, flat, plan: 'Push');
    }),
    prepare: _somethingElse,
  );
  testLooks(
    'try_other_plans',
    page: NoChangePage.new,
    argument: _bench,
    services: _with((writer) async {
      await train(writer, _bench, flat);
      await train(writer, 'squat', flat);
      await addPlan(writer, 'Push');
      await addPlan(writer, 'Upper body on Thursday', sets: 3);
      await addTest(writer, daysAgo: 9, exercise: 'squat', place: null);
    }),
    prepare: _somethingElse,
  );
  testLooks(
    'try_running',
    page: ExerciseProgressPage.new,
    argument: _bench,
    services: _with((writer) async {
      await train(writer, _bench, flat);
      await addPlan(writer, 'Push', sets: 5);
      await addTest(writer, daysAgo: 9);
    }),
  );
  for (final (name, to, sets, pause) in [
    ('try_result_better', 90.0, 5, 0),
    ('try_result_worse', 70.0, 5, 0),
    ('try_result_cannot_tell', 80.0, 5, 0),
    ('try_result_pause', 85.0, 5, 24),
  ]) {
    testLooks(
      name,
      page: TestResultPage.new,
      argument: _bench,
      services: _with((writer) async {
        await addPlan(writer, 'Push', sets: 5);
        await trainAroundTest(writer, to: to, sets: sets, pause: pause);
        await addTest(writer, daysAgo: 56);
      }),
    );
  }
  testLooks(
    'try_result_plans',
    page: TestResultPage.new,
    argument: _bench,
    services: _with((writer) async {
      const more = Effort(weightGrams: 82500, reps: 8);
      await addPlan(writer, 'Push', target: more);
      await addPlan(writer, 'Upper body on Thursday', target: more);
      await trainAroundTest(writer, sets: 4);
      for (final plan in ['Push', 'Upper body on Thursday']) {
        await addTest(
          writer,
          daysAgo: 56,
          place: '$plan $_bench',
          change: ProgressChange.moreWeight,
          setsAfter: 4,
          before: Effort(weightGrams: plan == 'Push' ? 80000 : 60000, reps: 8),
          after: more,
        );
      }
    }),
  );
  testLooks(
    'try_question',
    page: WorkoutDonePage.new,
    argument: '$_bench.15',
    services: _with((writer) async {
      await train(writer, _bench, flat);
      await addPlan(writer, 'Push');
    }),
  );
}
