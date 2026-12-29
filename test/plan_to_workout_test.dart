// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/plans/plan_content.dart';
import 'package:jolokilo/features/plans/plan_page.dart';
import 'package:jolokilo/features/plans/plans_page.dart';
import 'package:jolokilo/features/workout/workout_done_page.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:material_ui/material_ui.dart';

import 'features/workout/samples.dart' show Clock, clockOfToday, leaveRest;
import 'support/looks.dart';
import 'support/services.dart';

/// The way every new user goes, through the real pages on a real database: a
/// starter plan, a whole workout with it, and a plan that changes afterwards.
void main() {
  late AppServices services;
  late Clock clock;

  /// Texts with numbers have spaces that don't break.
  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  /// Taps as somebody who waits a moment between two taps.
  Future<void> tap(WidgetTester tester, Object what) async {
    final target = (what is String ? text(what) : what as Finder).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    clock.forward(seconds: 2);
    await tester.pump(const Duration(milliseconds: 1100));
    await leaveRest(tester);
  }

  Future<void> openPlans(WidgetTester tester) async {
    AppRoute.plans
        .open<void>(tester.element(find.byType(Scaffold).first))
        .ignore();
    await tester.pumpAndSettle();
  }

  /// Everything stored about workouts, value by value.
  Future<List<Map<String, Object?>>> storedWorkouts() async => [
    for (final table in [
      'workout',
      'workout_exercise',
      'workout_exercise_muscle',
      'logged_set',
    ])
      for (final row in await services.database.read.sql(
        'SELECT * FROM $table ORDER BY rowid',
      ))
        row.columns,
  ];

  testWidgets('a starter plan, a whole workout, and changing the plan leaves '
      'that workout as it was', (tester) async {
    setPhone(tester);
    clock = clockOfToday();
    services = await openServices(tester, now: clock.call);
    await startApp(tester, services: services);
    await openPlans(tester);
    await tap(tester, find.byType(TextButton).first);
    await tap(tester, 'Push, pull, legs');
    expect(find.byType(PlansPage), findsOneWidget);

    final library = await PlanStore(services.database).read();
    final push = library.plansIn(library.current!.id).first.plan;
    Future<PlanContent> plan() async =>
        (await PlanEditor(services.database)
            .read(push.id, await services.exerciseList))!;
    final exercises = (await plan()).exercises;
    expect(exercises, hasLength(5));

    await tap(tester, push.name);
    expect(find.byType(PlanPage), findsOneWidget);
    await tap(tester, 'Start workout');
    expect(find.byType(WorkoutPage), findsOneWidget);
    for (final (index, it) in exercises.indexed) {
      expect(text(it.exercise.nameIn('en')), findsOneWidget);
      expect(it.exercise.kind, ExerciseKind.weightAndReps);
      final reps = it.planned.target.reps;
      await tap(tester, 'Enter weight');
      tester.testTextInput.enterText('40');
      await tester.pumpAndSettle();
      await tap(tester, 'Save set: 40 kg × $reps');
      for (var set = 1; set < it.planned.sets; set++) {
        await tap(tester, 'Same again: 40 kg × $reps');
      }
      await tap(
        tester,
        index + 1 < exercises.length
            ? 'Next: ${exercises[index + 1].exercise.nameIn('en')}'
            : 'Finish workout',
      );
    }
    expect(find.byType(WorkoutDonePage), findsOneWidget);
    await tap(tester, 'Done');
    expect(find.byType(TabsPage), findsOneWidget);
    expect(await services.workouts.running(), isNull);

    final before = await storedWorkouts();
    final past = (await services.workouts.past()).single.workout;
    final sets = [for (final it in exercises) it.planned.sets];
    final view = (await services.workouts.workout(past.id))!;
    expect([for (final it in view.exercises) it.sets.length], sets);

    // Other numbers, one exercise less, one more, another order and name.
    await openPlans(tester);
    await tap(tester, push.name);
    await tap(tester, 'Change plan');
    await tap(tester, 'Bench press');
    await tap(tester, find.bySemanticsLabel('Sets: more'));
    await tap(tester, find.bySemanticsLabel('Repetitions: less'));
    await tap(tester, 'Save');
    await tap(tester, 'Incline press');
    await tap(tester, find.byTooltip('Remove from plan'));
    await tap(tester, 'Add exercise');
    await tap(tester, 'Squat');
    await tap(tester, 'Take this exercise');
    await tap(tester, 'Done, 1 exercise chosen');
    final lines = tester.getCenter(text('Bench press'));
    await tester.timedDragFrom(
      Offset(32, lines.dy),
      const Offset(0, 90),
      const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Rename plan');
    await tester.enterText(find.byType(TextField), 'Monday');
    await tap(tester, 'Save');
    await tap(tester, 'Done');

    final changed = await plan();
    expect(changed.plan.name, 'Monday');
    expect(
      [
        for (final it in changed.exercises)
          (it.exercise.id, it.planned.sets, it.planned.target.reps),
      ],
      [
        ('overhead_press', 3, 10),
        ('bench_press', 4, 9),
        ('side_raise', 3, 12),
        ('triceps_pushdown', 3, 12),
        ('squat', 3, 10),
      ],
    );
    expect(await storedWorkouts(), before);

    // The next workout is the changed plan, with the numbers of last time.
    clock.forward(days: 2);
    await tap(tester, 'Start workout');
    expect(text('Overhead press'), findsOneWidget);
    expect(text('Last time, 29 Dec: 40 kg × 10'), findsOneWidget);
    expect((await services.workouts.running())!.workout.planName, 'Monday');
  });
}
