// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/data/history/history_queries.dart';
import 'package:jolokilo/data/muscles/limits_store.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:jolokilo/widgets/number_stepper.dart';
import 'package:material_ui/material_ui.dart';

import 'features/muscles/sample_split.dart';
import 'features/workout/samples.dart';
import 'plans/editor/samples.dart';
import 'support/keyboard.dart';
import 'support/looks.dart';
import 'support/services.dart';

/// Every number field of the app, key by key, on its real page and database.
void main() {
  late AppServices services;

  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what.last);
    await lookAt(tester);
    await tester.tap(what.last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
  }

  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (it) => it is NumberStepper && it.label == label,
    ),
    matching: find.byType(TextField),
  );

  Finder plus(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (it) => it is NumberStepper && it.label == label,
    ),
    matching: find.byWidgetPredicate(
      (it) => it is AppIcon && it.icon == AppIcons.plus,
    ),
  );

  /// Opens the field, presses the keys, and looks what stands there.
  Future<void> type(
    WidgetTester tester,
    String label,
    String keys, {
    required String shows,
  }) async {
    await tap(tester, field(label));
    await press(tester, keys);
    expect(typed(tester), shows, reason: label);
  }

  Future<void> hold(WidgetTester tester, String label, {int steps = 8}) async {
    await tester.ensureVisible(plus(label));
    await lookAt(tester);
    final finger = await tester.startGesture(tester.getCenter(plus(label)));
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 1; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await finger.up();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
  }

  Future<void> workout(
    WidgetTester tester,
    String plan, {
    bool past = true,
  }) async {
    setPhone(tester);
    (services, _) = await openWorkouts(tester, past: past);
    await startApp(tester, services: services);
    startWorkout(tester.element(find.byType(TabsPage)), plan).ignore();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
  }

  Future<List<Effort>> sets() async => [
    for (final it in (await services.workouts.running())!.exercises)
      for (final set in it.sets) set.set.done,
  ];

  void expectSet(Effort set, {int? grams, int? reps, int? seconds}) =>
      expect((set.weightGrams, set.reps, set.seconds), (grams, reps, seconds));

  testWidgets('the very first set: weight, repetitions, seconds', (
    tester,
  ) async {
    await workout(tester, 'home', past: false);
    await tap(tester, text('Enter weight'));
    await press(tester, '42,5');
    expect(typed(tester), '42,5');
    await press(tester, '$erase$erase.75');
    expect(typed(tester), '42.75');
    await press(tester, '$erase$erase$erase$erase$erase');
    expect(typed(tester), '');
    await press(tester, '102.5');
    await type(tester, 'Repetitions', '12', shows: '12');
    await press(tester, '$erase$erase');
    expect(typed(tester), '');
    await press(tester, '15');
    await tap(tester, text('Save set: 102.5 kg × 15'));
    expectSet((await sets()).single, grams: 102500, reps: 15);

    await leaveRest(tester);
    final view = (await services.workouts.running())!;
    await services.workouts.openExercise(view.exercises.last.exercise.id);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
    await type(tester, 'Seconds', '9${erase}120', shows: '120');
    await tap(tester, text('Save set: 120 seconds'));
    expectSet((await sets()).last, seconds: 120);
  });

  testWidgets('"Change the numbers", and correcting a set', (tester) async {
    await workout(tester, 'push');
    await tap(tester, text('Change the numbers'));
    await type(tester, 'Weight', '85', shows: '85');
    await type(tester, 'Repetitions', '12', shows: '12');
    await tap(tester, text('Save set'));
    expectSet((await sets()).single, grams: 85000, reps: 12);

    await leaveRest(tester);
    await tap(tester, text('85 kg × 12'));
    await type(tester, 'Weight', '87,25', shows: '87,25');
    // Tapped once more, a key replaces all of it.
    await type(tester, 'Repetitions', erase, shows: '');
    await press(tester, '10');
    await tap(tester, text('Save change'));
    expectSet((await sets()).single, grams: 87250, reps: 10);
  });

  testWidgets('holding plus goes on, also from an empty field', (tester) async {
    await workout(tester, 'home', past: false);
    await tap(tester, text('Enter weight'));
    await hold(tester, 'Weight');
    await hold(tester, 'Repetitions');
    final numbers = find.textContaining('Save set');
    expect(
      tester.widget<Text>(numbers).data!.replaceAll('\u00a0', ' '),
      'Save set: 20 kg × 16',
    );
    await tap(tester, numbers);
    await leaveRest(tester);
    await tap(tester, text('Change the numbers'));
    await hold(tester, 'Weight', steps: 5);
    await tap(tester, text('Save set'));
    expect([for (final it in await sets()) it.weightGrams], [20000, 32500]);
  });

  testWidgets('an exercise in a plan', (tester) async {
    setPhone(tester);
    services = await openServices(tester, fill: fillEditorPlans);
    await startApp(tester, services: services);
    Future<PlanExercise> store(String id, Future<void> Function() types) async {
      AppRoute.planExercise
          .open<void>(tester.element(find.byType(Scaffold).first), argument: id)
          .ignore();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 1100));
      await types();
      await tap(tester, text('Save'));
      return (await services.database.read.one(PlanExercises.table, id))!;
    }

    var row = await store('push_bench_press', () async {
      await type(tester, 'Sets', erase, shows: '');
      await press(tester, '12');
      await type(tester, 'Weight', '8$erase', shows: '');
      await press(tester, '72.5');
      await type(tester, 'Repetitions', '15', shows: '15');
      await press(tester, '$erase$erase');
      expect(typed(tester), '');
      await press(tester, '20');
      await type(tester, 'Rest', '90', shows: '90');
      await press(tester, '$erase${erase}2:30');
      expect(typed(tester), '2:30');
    });
    expect((row.sets, row.restSeconds), (12, 150));
    expectSet(row.target, grams: 72500, reps: 20);
    row = await store('push_bench_press', () async {
      // An empty weight is a weight nobody knows yet.
      await type(tester, 'Weight', erase, shows: '');
      await type(tester, 'Rest', '2,5', shows: '2,5');
      await hold(tester, 'Sets', steps: 4);
    });
    expect((row.sets, row.restSeconds), (16, 150));
    expectSet(row.target, reps: 20);
    row = await store(
      'kinds_plank',
      () => type(tester, 'Seconds', '100', shows: '100'),
    );
    expectSet(row.target, seconds: 100);
  });

  testWidgets('an exercise in a plan, each set', (tester) async {
    setPhone(tester);
    services = await openServices(tester, fill: fillEditorPlans);
    await startApp(tester, services: services);
    AppRoute.planExercise
        .open<void>(
          tester.element(find.byType(Scaffold).first),
          argument: 'push_bench_press',
        )
        .ignore();
    await tester.pumpAndSettle();
    await tap(tester, text('Different for each set'));
    await type(tester, 'Weight', erase, shows: '');
    await press(tester, '62.5');
    await type(tester, 'Repetitions', '$erase${erase}15', shows: '15');
    // Closed, so that only one set has fields.
    await tap(tester, text('Set 1'));
    await tap(tester, text('Set 4'));
    await type(tester, 'Weight', '100', shows: '100');
    await type(tester, 'Repetitions', '3', shows: '3');
    // "1" on the way takes the other sets away for a moment only.
    await type(tester, 'Sets', '$erase${erase}10', shows: '10');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    await type(tester, 'Sets', '5', shows: '5');
    await tap(tester, text('Save'));
    final row = (await services.database.read.one(
      PlanExercises.table,
      'push_bench_press',
    ))!;
    final goals = (await services.database.read.withGoals(row)).goals.each;
    expect(goals, hasLength(5));
    expectSet(goals[0], grams: 62500, reps: 15);
    expectSet(goals[1], grams: 80000, reps: 8);
    expectSet(goals[2], grams: 80000, reps: 8);
    expectSet(goals[3], grams: 100000, reps: 3);
    expectSet(goals[4], grams: 100000, reps: 3);
  });

  testWidgets('cardio', (tester) async {
    await workout(tester, 'push');
    await services.workouts.finish(
      (await services.workouts.running())!.workout.id,
    );
    await tester.pumpAndSettle();
    AppRoute.cardio
        .open<void>(tester.element(find.byType(Scaffold).first))
        .ignore();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
    await type(tester, 'Time', '4$erase', shows: '');
    await press(tester, '105');
    await type(tester, 'Distance', '12,75', shows: '12,75');
    await tap(tester, text('Save'));
    final entry =
        ((await services.database.read.history()).first as PastCardio).entry;
    expect((entry.durationSeconds, entry.distanceMetres), (105 * 60, 12750));
  });

  testWidgets('how often a week a plan is done', (tester) async {
    setPhone(tester);
    services = await openServices(tester, fill: fillSplit);
    await startApp(tester, services: services);
    await tap(tester, text('Muscles'));
    await tap(tester, text('Change'));
    await type(tester, 'Push, times a week', erase, shows: '');
    await press(tester, '14');
    // More than twice a day is not taken.
    await type(tester, 'Pull, times a week', '15', shows: '1');
    // An empty field is no answer: the number stays.
    await type(tester, 'Legs, times a week', erase, shows: '');
    await tap(tester, text('Save'));
    expect(
      {
        for (final it in await services.database.read.all(Plans.table))
          it.id: it.timesPerWeek,
      },
      {'push': 14, 'pull': 1, 'legs': 2},
    );
  });

  testWidgets('my limits', (tester) async {
    setPhone(tester);
    services = await openServices(tester);
    await startApp(tester, services: services);
    AppRoute.limits
        .open<void>(tester.element(find.byType(Scaffold).first))
        .ignore();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
    await type(tester, 'Enough starts at', '8', shows: '8');
    await type(tester, 'A lot starts above', erase, shows: '');
    // The third digit is not taken.
    await press(tester, '160');
    expect(typed(tester), '16');
    await tap(tester, text('Save'));
    expect(
      (await services.database.muscleLimits()).forAll,
      SetLimits.of(enoughFrom: 8, enoughUpTo: 16),
    );
  });

  test('no other page has a number field without a test here', () {
    // Names and notes are plain texts and have their own tests.
    expect(numberFieldFiles(), [
      'lib/features/cardio/cardio_page.dart',
      'lib/features/muscles/limits_page.dart',
      'lib/features/muscles/often_page.dart',
      'lib/features/plans/editor/set_goals_list.dart',
      'lib/features/plans/plan_exercise_page.dart',
      'lib/features/workout/parts/effort_entry.dart',
    ]);
  });
}

List<String> numberFieldFiles() => [
  for (final file in Directory('lib/features').listSync(recursive: true))
    if (file is File && file.readAsStringSync().contains('NumberStepper('))
      file.path,
]..sort();
