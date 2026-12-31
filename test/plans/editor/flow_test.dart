// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ui';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/plan_content.dart';
import 'package:jolokilo/features/exercises/pick_exercise_page.dart';
import 'package:jolokilo/features/plans/change_plan_page.dart';
import 'package:jolokilo/features/plans/plan_page.dart';
import 'package:jolokilo/features/plans/plans_page.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:jolokilo/pictures/body_picture.dart';
import 'package:jolokilo/pictures/muscle.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'samples.dart';

/// Taps through the pages as a user does, with the real pages and database.
void main() {
  late AppServices services;

  Future<void> open(
    WidgetTester tester,
    AppRoute route, {
    String? argument,
    bool filled = true,
    String language = 'en',
  }) async {
    setPhone(tester, language: language);
    services = await openServices(
      tester,
      fill: filled ? fillEditorPlans : null,
    );
    await startApp(tester, services: services);
    route
        .open<void>(
          tester.element(find.byType(Scaffold).first),
          argument: argument,
        )
        .ignore();
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await lookAt(tester);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text).last);

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<PlanContent> content(String id) async =>
      (await PlanEditor(services.database)
          .read(id, await services.exerciseList))!;
  Future<List<String>> exercises(String id) async => [
    for (final it in (await content(id)).exercises) it.exercise.id,
  ];
  Future<PlanExercise> row(String id) async =>
      (await services.database.read.one(PlanExercises.table, id))!;

  for (final (language, choice, folder, plans) in [
    ('en', 'Full body', 'Full body', ['Full body']),
    (
      'de',
      'Ober- und Unterkörper',
      'Ober- und Unterkörper',
      ['Oberkörper', 'Unterkörper'],
    ),
    ('pl', 'Push, pull, nogi', 'Push, pull, nogi', ['Push', 'Pull', 'Nogi']),
  ]) {
    testWidgets('starter plans in $language', (tester) async {
      await open(tester, AppRoute.plans, filled: false, language: language);
      await tap(tester, find.byType(TextButton).first);
      // Two quick taps make them once.
      await tester.tap(find.text(choice));
      await tester.tap(find.text(choice), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(PlansPage), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      final library = await PlanStore(services.database).read();
      expect(library.folders.single.name, folder);
      expect(library.current, isNotNull);
      expect([
        for (final it in library.plansIn(library.current!.id)) it.plan.name,
      ], plans);
      await tap(tester, find.byType(SnackBarAction));
      expect((await PlanStore(services.database).read()).isEmpty, isTrue);
    });
  }

  testWidgets('the empty plan stands above the starter plans', (tester) async {
    await open(tester, AppRoute.newPlan, filled: false);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    for (final starter in ['Full body', 'Push, pull, legs']) {
      expect(top('Empty plan'), lessThan(top(starter)));
    }
  });

  testWidgets('an empty plan: each choice is stored at once', (tester) async {
    await open(tester, AppRoute.newPlan, filled: false);
    await tapText(tester, 'Empty plan');
    // Android could end the app from here on.
    final plan = (await PlanStore(
      services.database,
    ).read()).withoutFolder.single.plan;
    expect(plan.name, 'My plan');

    // Without scrolling: rows out of sight are not there.
    Future<void> pick(String name) async {
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    await pick('Squat');
    await tapText(tester, 'Take this exercise');
    expect(await exercises(plan.id), ['squat']);
    await pick('Leg press');
    await tapText(tester, 'Take this exercise');
    expect(await exercises(plan.id), ['squat', 'leg_press']);
    await pick('Squat');
    await tapText(tester, 'Don’t take it after all');
    expect(await exercises(plan.id), ['leg_press']);
    await tapText(tester, 'Done, 1 exercise chosen');
    expect(await exercises(plan.id), ['leg_press']);

    expect(find.byType(ChangePlanPage), findsOneWidget);
    await tapText(tester, 'Rename plan');
    await tester.enterText(find.byType(TextField), 'Monday');
    await tapText(tester, 'Save');
    expect(find.text('Change Monday'), findsOneWidget);
    await tapText(tester, 'Done');
    expect(find.byType(PlanPage), findsOneWidget);
    expect(find.text('3 sets, 10 reps'), findsOneWidget);
  });

  testWidgets('an exercise found by an everyday word, then an own one with a '
      'long name from the search, are in the plan at once', (tester) async {
    await open(tester, AppRoute.changePlan, argument: 'empty');
    await tapText(tester, 'Add exercise');
    Future<void> search(String text) async {
      await tester.enterText(find.byType(EditableText).last, text);
      await tester.pumpAndSettle();
    }

    await search('ohp');
    await tapText(tester, 'Overhead press');
    await tapText(tester, 'Take this exercise');
    expect(await exercises('empty'), ['overhead_press']);

    await search('Xylophone ' * 8);
    await tapText(tester, 'My exercise is missing');
    tester.widget<BodyPicture>(find.byType(BodyPicture).last).onMuscleTap!(
      Muscle.lats,
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Save exercise');
    final own = (await content('empty')).exercises.last.exercise;
    expect(own.isOwn, isTrue);
    expect(own.nameIn('en'), ('Xylophone ' * 6).trim());
    await tapText(tester, 'Done, 2 exercises chosen');
    expect(find.text(own.nameIn('en')), findsOneWidget);
    expect(await exercises('empty'), ['overhead_press', own.id]);
  });

  testWidgets('an own exercise that goes to the bin right after it was chosen '
      'is not chosen any more, and with "Undo" it is again', (tester) async {
    await open(tester, AppRoute.changePlan, argument: 'empty');
    final id = await services.database.addOwnExercise(
      name: 'Garage press',
      kind: ExerciseKind.weightAndReps,
      muscles: {TrainedMuscle.chest: MuscleRole.main},
    );
    await tapText(tester, 'Add exercise');
    await tapText(tester, 'Garage press');
    await tapText(tester, 'Take this exercise');
    expect(await exercises('empty'), [id]);

    await tapText(tester, 'Garage press');
    await tapText(tester, 'Change exercise');
    await tapText(tester, 'Move to the bin');
    expect(find.byType(PickExercisePage), findsOneWidget);
    expect(find.textContaining('Done, '), findsNothing);
    expect(await exercises('empty'), isEmpty);

    await tapText(tester, 'Undo');
    expect(find.text('Done, 1 exercise chosen'), findsOneWidget);
    expect(await exercises('empty'), [id]);
    await tapText(tester, 'Done, 1 exercise chosen');
    expect(find.text('Garage press'), findsOneWidget);
  });

  testWidgets('an empty plan can’t be started and says why', (tester) async {
    await open(tester, AppRoute.plan, argument: 'empty');
    expect(find.text('Add an exercise, then you can start.'), findsOneWidget);
    await tapText(tester, 'Start workout');
    expect(find.byType(WorkoutPage), findsNothing);
    expect(await services.database.read.all(Workouts.table), isEmpty);
    expect(find.text('Add exercise'), findsOneWidget);
  });

  testWidgets('start a workout', (tester) async {
    await open(tester, AppRoute.plan, argument: 'push');
    await tester.tap(find.text('Start workout'));
    await tester.tap(find.text('Start workout'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsOneWidget);
    final copies = await services.database.read.all(
      WorkoutExercises.table,
      orderBy: 'position',
    );
    expect(copies.first.exerciseName, 'Bench press');
    await tester.tap(find.byTooltip('End workout'));
    await tester.pumpAndSettle();
    expect(find.byType(PlanPage), findsOneWidget);
  });

  testWidgets('change the order by the lines and by holding', (tester) async {
    await open(tester, AppRoute.changePlan, argument: 'push');
    Future<void> drag(Offset start, double by, {Duration? hold}) async {
      final finger = await tester.startGesture(start);
      if (hold != null) await tester.pump(hold);
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(0, by / 10));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await finger.up();
      await tester.pumpAndSettle();
    }

    final bench = find.text('Bench press');
    await drag(Offset(32, tester.getCenter(bench).dy), 150);
    expect((await exercises('push')).take(3), [
      'incline_press',
      'overhead_press',
      'bench_press',
    ]);
    await drag(
      tester.getCenter(bench),
      -150,
      hold: const Duration(milliseconds: 700),
    );
    expect((await exercises('push')).first, 'bench_press');
    expect(tester.getCenter(bench).dy, lessThan(250));
  });

  testWidgets('change the order with a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, AppRoute.changePlan, argument: 'push');
    Map<String, int> actions(String name) => {
      for (final id
          in tester
              .getSemantics(find.text(name))
              .getSemanticsData()
              .customSemanticsActionIds!)
        CustomSemanticsAction.getAction(id)!.label!: id,
    };
    // The spoken name, the tap and the actions belong to one thing.
    expect(
      tester.getSemantics(find.text('Incline press')),
      isSemantics(label: 'Incline press\n3 sets', hasTapAction: true),
    );
    expect(actions('Bench press').keys, isNot(contains('Move up')));
    final node = tester.getSemantics(find.text('Incline press'));
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        viewId: tester.view.viewId,
        nodeId: node.id,
        arguments: actions('Incline press')['Move up'],
      ),
    );
    await tester.pumpAndSettle();
    expect((await exercises('push')).take(2), ['incline_press', 'bench_press']);
    handle.dispose();
  });

  group('one exercise', () {
    Future<void> openBench(WidgetTester tester) async {
      await open(tester, AppRoute.changePlan, argument: 'push');
      await tapText(tester, 'Bench press');
    }

    Finder plus(String label) => find.bySemanticsLabel('$label: more');

    testWidgets('save, with the weight in all plans', (tester) async {
      await openBench(tester);
      await tap(tester, plus('Weight'));
      await tap(tester, plus('Rest'));
      await tapText(tester, 'Use this weight in all my plans');
      await tapText(tester, 'Save');
      expect(find.byType(ChangePlanPage), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      final bench = await row('push_bench_press');
      expect((bench.target.weightGrams, bench.restSeconds), (82500, 135));
      expect((await row('full_bench_press')).target.weightGrams, 82500);
    });

    testWidgets('going back keeps the numbers and offers undo', (tester) async {
      await openBench(tester);
      await tap(tester, plus('Sets'));
      await back(tester);
      expect(find.text('“Bench press” is changed'), findsOneWidget);
      expect((await row('push_bench_press')).sets, 5);
      await tapText(tester, 'Undo');
      expect((await row('push_bench_press')).sets, 4);

      // Without a change there is nothing to say.
      await tapText(tester, 'Bench press');
      await back(tester);
      expect(find.byType(ChangePlanPage), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('an old "Undo" does not take a later "Save" away', (
      tester,
    ) async {
      await openBench(tester);
      await tap(tester, plus('Sets'));
      await back(tester);
      expect(find.text('Undo'), findsOneWidget);
      await tapText(tester, 'Bench press');
      expect(find.text('Undo'), findsNothing);
      await tap(tester, plus('Weight'));
      await tapText(tester, 'Save');
      expect(find.byType(SnackBar), findsNothing);
      final bench = await row('push_bench_press');
      expect((bench.sets, bench.target.weightGrams), (5, 82500));
    });

    testWidgets('leaving the app stores the numbers', (tester) async {
      await openBench(tester);
      await tapText(tester, 'Use this weight in all my plans');
      await tester.enterText(find.byType(TextField).at(1), '100');
      void go(AppLifecycleState state) =>
          tester.binding.handleAppLifecycleStateChanged(state);
      go(AppLifecycleState.inactive);
      go(AppLifecycleState.hidden);
      await tester.pumpAndSettle();
      expect((await row('push_bench_press')).target.weightGrams, 100000);
      expect((await row('full_bench_press')).target.weightGrams, 100000);

      // A number corrected afterwards is corrected in the other plan too.
      go(AppLifecycleState.inactive);
      go(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), '85');
      await tapText(tester, 'Save');
      expect((await row('push_bench_press')).target.weightGrams, 85000);
      expect((await row('full_bench_press')).target.weightGrams, 85000);
    });

    testWidgets('back to the old numbers after leaving the app', (
      tester,
    ) async {
      await openBench(tester);
      await tap(tester, plus('Sets'));
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect((await row('push_bench_press')).sets, 5);
      await tap(tester, find.bySemanticsLabel('Sets: less'));
      await back(tester);
      expect(find.byType(ChangePlanPage), findsOneWidget);
      expect((await row('push_bench_press')).sets, 4);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('remove and undo', (tester) async {
      await openBench(tester);
      await tap(tester, find.byTooltip('Remove from plan'));
      expect(await exercises('push'), isNot(contains('bench_press')));
      expect(find.text('“Bench press” is out of the plan'), findsOneWidget);
      await tapText(tester, 'Undo');
      expect((await exercises('push')).first, 'bench_press');
    });
  });
}
