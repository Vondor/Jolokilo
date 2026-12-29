// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';
import 'package:jolokilo/features/exercises/exercise_page.dart';
import 'package:jolokilo/features/exercises/pick_exercise_page.dart';
import 'package:jolokilo/features/workout/change_set_page.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/features/workout/which_exercise_page.dart';
import 'package:jolokilo/features/workout/workout_done_page.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:jolokilo/widgets/app_messages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'samples.dart';

/// Whole workouts through the real pages on a real database.
void main() {
  late AppServices services;
  late Clock clock;

  Future<void> begin(WidgetTester tester, String plan) async {
    startWorkout(tester.element(find.byType(TabsPage)), plan).ignore();
    await tester.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester tester,
    String? plan, {
    bool past = true,
  }) async {
    setPhone(tester);
    (services, clock) = await openWorkouts(tester, past: past);
    await startApp(tester, services: services);
    if (plan != null) await begin(tester, plan);
  }

  /// Texts with numbers have spaces that don't break.
  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  /// Taps as somebody who waits a moment between two taps.
  Future<void> tap(WidgetTester tester, Object what) async {
    final target = (what is String ? text(what) : what as Finder).last;
    await tester.ensureVisible(target);
    await lookAt(tester);
    await tester.tap(target);
    await tester.pumpAndSettle();
    clock.forward(seconds: 2);
    await tester.pump(const Duration(milliseconds: 1100));
    await leaveRest(tester);
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  Finder icon(AppIcons icon) =>
      find.byWidgetPredicate((it) => it is AppIcon && it.icon == icon);

  Future<WorkoutView> running() async => (await services.workouts.running())!;

  /// "40 kg × 10 w" for a warm-up, in the order of the exercises.
  List<String> setsOf(WorkoutView view) => [
    for (final it in view.exercises)
      for (final set in it.sets)
        [
          if (set.set.done.weightGrams case final grams?) '${grams / 1000} ×',
          '${set.set.done.reps ?? '${set.set.done.seconds} s'}',
          if (set.isWarmup) 'w',
        ].join(' '),
  ];

  Future<WorkoutView> newest() async {
    final past = await services.workouts.past(limit: 1);
    return (await services.workouts.workout(past.single.workout.id))!;
  }

  testWidgets('the first workout, then the same again: kilos, repetitions, '
      'seconds', (tester) async {
    await start(tester, 'home', past: false);
    expect(text('First time'), findsOneWidget);
    expect(find.textContaining('Last time'), findsNothing);

    // The big button asks for what is missing and says what it will store.
    await tap(tester, 'Enter weight');
    expect(tester.testTextInput.isVisible, isTrue);
    tester.testTextInput.enterText('42,5');
    await tester.pumpAndSettle();
    expect(text('Save set: 42.5 kg × 8'), findsOneWidget);
    expect((await running()).isEmpty, isTrue);
    await tap(tester, 'Save set: 42.5 kg × 8');
    expect(setsOf(await running()), ['42.5 × 8']);
    expect(text('Rest'), findsOneWidget);

    await tap(tester, 'Same again: 42.5 kg × 8');
    expect(text('One more set'), findsOneWidget);
    await tap(tester, 'Next: Dips');
    expect(text('Weight'), findsNothing);
    await tap(tester, icon(AppIcons.plus));
    await tap(tester, 'Save set: 11 reps');
    // The plan says 10, so that is not the same again.
    await tap(tester, 'Save set: 10 reps');
    await tap(tester, 'Next: Plank');
    expect(text('Seconds'), findsOneWidget);
    await tap(tester, 'Save set: 45 seconds');
    // All done: no question any more.
    await tap(tester, 'Finish workout');
    expect(find.byType(WorkoutDonePage), findsOneWidget);
    expect(text('Done: Home'), findsOneWidget);
    expect(text('5'), findsOneWidget);
    expect(text('better than last time'), findsNothing);
    await tap(tester, 'Done');
    expect(find.byType(WorkoutDonePage), findsNothing);
    expect(find.byType(WorkoutPage), findsNothing);

    clock.forward(days: 2);
    await begin(tester, 'home');
    expect(text('Last time, 29 Dec: 42.5 kg × 8'), findsOneWidget);
    await tap(tester, 'Same again: 42.5 kg × 8');
    expect(text('Last time, 29 Dec'), findsOneWidget);
    await tap(tester, 'Same again: 42.5 kg × 8');
    await tap(tester, 'Next: Dips');
    await tap(tester, 'Same again: 11 reps');
    await tap(tester, 'Same again: 10 reps');
    await tap(tester, 'Next: Plank');
    await tap(tester, 'Same again: 45 seconds');
    expect(setsOf(await running()), [
      '42.5 × 8',
      '42.5 × 8',
      '11',
      '10',
      '45 s',
    ]);
  });

  testWidgets('a quick second tap on "Save set" stores one set', (
    tester,
  ) async {
    await start(tester, 'push');
    await tap(tester, 'Change the numbers');
    final save = tester.getCenter(text('Save set'));
    for (var i = 0; i < 8; i++) {
      await tester.tapAt(save);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    await leaveRest(tester);
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(find.byType(ChangeSetPage), findsNothing);
    expect((await running()).setsDone, 1);
  });

  testWidgets('warm-ups, a mark by hand and notes, now and next time', (
    tester,
  ) async {
    await start(tester, 'legs');
    expect(
      text(
        '40 kg × 10 and 70 kg × 5. Lighter sets before the first heavy one '
        'don’t count.',
      ),
      findsOneWidget,
    );
    expect(text('Set 2: Belt on'), findsOneWidget);

    await tap(tester, 'Change the numbers');
    await type(tester, find.byType(TextField).first, '40');
    await type(tester, find.byType(TextField).last, '10');
    await tap(tester, 'Save set');
    expect(text('Warm-up'), findsNWidgets(2)); // the box and the set
    expect(text('Set 1'), findsOneWidget);
    await tap(tester, 'Same again: 100 kg × 8');
    expect(setsOf(await running()), ['40.0 × 10 w', '100.0 × 8']);

    // 90 kg would count, but the user says it was a warm-up.
    await tap(tester, 'Change the numbers');
    await type(tester, find.byType(TextField).first, '90');
    await tap(tester, 'This was a warm-up');
    await tap(tester, 'Add a note');
    await type(tester, find.byType(TextField).last, ' Knees out ');
    await tap(tester, 'Done');
    expect(text('Knees out'), findsOneWidget);
    await tap(tester, 'Save set');
    expect(setsOf(await running()), ['40.0 × 10 w', '100.0 × 8', '90.0 × 8 w']);
    expect(text('Knees out'), findsOneWidget);
    await tap(tester, find.byTooltip('End workout'));
    expect(text('You did 1 of 7 sets. It is saved.'), findsOneWidget);
    await tap(tester, 'Finish workout');
    await tap(tester, 'Done');

    clock.forward(days: 2);
    await begin(tester, 'legs');
    expect(text('Warm-up: Knees out'), findsOneWidget);
    expect(
      text(
        '40 kg × 10 and 90 kg × 8. Lighter sets before the first heavy one '
        'don’t count.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('correct a set, remove one, take it back', (tester) async {
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    await tap(tester, 'Same again: 80 kg × 8');
    await tap(tester, icon(AppIcons.check).first);
    expect(text('Bench press, saved'), findsOneWidget);
    await type(tester, find.byType(TextField).first, '82.5');
    await tap(tester, 'Save change');
    expect(setsOf(await running()), ['82.5 × 8', '80.0 × 8']);
    expect(text('82.5 kg × 8'), findsOneWidget);

    await tap(tester, icon(AppIcons.check).last);
    await tap(tester, 'Remove');
    expect(text('Set 2 removed'), findsOneWidget);
    expect(setsOf(await running()), ['82.5 × 8']);
    await tap(tester, 'Undo');
    expect(setsOf(await running()), ['82.5 × 8', '80.0 × 8']);

    // Going back changes nothing.
    await tap(tester, icon(AppIcons.check).first);
    await type(tester, find.byType(TextField).first, '10');
    await tap(tester, find.byTooltip('Back'));
    expect(setsOf(await running()), ['82.5 × 8', '80.0 × 8']);
  });

  testWidgets('no numbers, no button', (tester) async {
    await start(tester, 'push');
    await tap(tester, 'Change the numbers');
    AppButton save() =>
        tester.widget(find.widgetWithText(AppButton, 'Save set'));
    expect(save().onPressed, isNotNull);
    for (final wrong in ['', '0']) {
      await type(tester, find.byType(TextField).last, wrong);
      await tester.pumpAndSettle();
      expect(save().onPressed, isNull, reason: '"$wrong"');
    }
    await type(tester, find.byType(TextField).last, '6');
    await tester.pumpAndSettle();
    expect(save().onPressed, isNotNull);
    expect(text('Muscle building starts at 7 reps'), findsOneWidget);
    expect(
      text('6 reps count as max strength. Both are fine.'),
      findsOneWidget,
    );
    await type(tester, find.byType(TextField).last, '21');
    await tester.pumpAndSettle();
    expect(text('Muscle building goes up to 20 reps'), findsOneWidget);
    await type(tester, find.byType(TextField).last, '20');
    await tester.pumpAndSettle();
    expect(text('Endurance starts at 21 reps'), findsOneWidget);
  });

  testWidgets('any order, one that is not in the plan, one more set', (
    tester,
  ) async {
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    await tap(tester, 'Next exercise');
    expect(text('1 of 4 sets done'), findsOneWidget);
    await tap(tester, 'Side raise');
    expect(text('Push, exercise 4 of 5'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'Same again: 10 kg × 12');
    }
    await tap(tester, 'One more set');
    expect(text('Set 4'), findsOneWidget);
    await tap(tester, 'Same again: 10 kg × 12');
    expect(text('Next: Triceps pushdown'), findsOneWidget);

    // The machine is taken: another exercise instead.
    await tap(tester, 'Other exercise');
    await tap(tester, 'An exercise that’s not in the plan');
    expect(find.byType(PickExercisePage), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'hammer curl');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Hammer curl').last);
    expect(find.byType(ExercisePage), findsOneWidget);
    await tap(tester, 'Take this exercise');
    expect(find.byType(WhichExercisePage), findsNothing);
    expect(text('Push, exercise 6 of 6'), findsOneWidget);
    expect(text('Set 1'), findsOneWidget);
    expect(text('Tap to enter reps'), findsOneWidget);
    await tap(tester, 'Enter weight');
    tester.testTextInput.enterText('14');
    await tester.pumpAndSettle();
    await tap(tester, 'Enter repetitions');
    tester.testTextInput.enterText('9');
    await tester.pumpAndSettle();
    await tap(tester, 'Save set: 14 kg × 9');
    // Nobody planned how many: it goes on until the user moves on.
    await tap(tester, 'Same again: 14 kg × 9');

    // Back to the one that was left.
    await tap(tester, 'Next: Bench press');
    await tap(tester, 'Same again: 80 kg × 8');
    expect(setsOf(await running()), [
      '80.0 × 8',
      '80.0 × 8',
      for (var i = 0; i < 4; i++) '10.0 × 12',
      '14.0 × 9',
      '14.0 × 9',
    ]);
  });

  testWidgets('with one more set wanted, a finished workout asks, too', (
    tester,
  ) async {
    await start(tester, 'home', past: false);
    await services.workouts.next(0, kilos(40, 8));
    await services.workouts.next(0, kilos(40, 8));
    await services.workouts.next(1, const Effort(reps: 10));
    await services.workouts.next(1, const Effort(reps: 10));
    await services.workouts.next(2, const Effort(seconds: 45));
    await tester.pumpAndSettle();
    await tap(tester, 'One more set');
    await tap(tester, find.byTooltip('End workout'));
    expect(text('Finish now?'), findsOneWidget);
    await tap(tester, 'Keep training');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, 'Finish workout');
    expect(find.byType(WorkoutDonePage), findsOneWidget);
  });

  testWidgets('with an extra exercise open, a finished plan asks, too', (
    tester,
  ) async {
    await start(tester, 'home', past: false);
    await services.workouts.next(0, kilos(40, 8));
    await services.workouts.next(0, kilos(40, 8));
    await services.workouts.next(1, const Effort(reps: 10));
    await services.workouts.next(1, const Effort(reps: 10));
    await services.workouts.next(2, const Effort(seconds: 45));
    final id = (await running()).workout.id;
    await services.workouts.addExercise(
      id,
      'side_raise',
      nameOf: (_) => 'Side raise',
    );
    await services.workouts.next(3, kilos(10, 12));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(text('Finish now?'), findsOneWidget);
    expect((await running()).workout.id, id);
    await tap(tester, 'Keep training');
    expect(text('Same again: 10 kg × 12'), findsOneWidget);
    // The button says what it does, so it does not ask.
    await tap(tester, 'Finish workout');
    expect(find.byType(WorkoutDonePage), findsOneWidget);
  });

  testWidgets('first time in this plan, but not in another one', (
    tester,
  ) async {
    await start(tester, 'home');
    expect(text('First time in this plan'), findsOneWidget);
    expect(find.textContaining('Last time'), findsNothing);
    // The plan has no weight: that of the other plan is filled in.
    expect(text('Save set: 80 kg × 8'), findsOneWidget);
  });

  testWidgets('leaving early asks once and keeps the sets', (tester) async {
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    // The phone's own back button does the same as the cross.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(text('Finish now?'), findsOneWidget);
    await tap(tester, 'Keep training');
    expect(find.byType(WorkoutPage), findsOneWidget);

    await tap(tester, find.byTooltip('End workout'));
    final yes = text('Finish workout');
    await tester.tap(yes);
    await tester.tap(yes, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(yes, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutDonePage), findsOneWidget);
    expect(await services.workouts.running(), isNull);
    expect(setsOf(await newest()), ['80.0 × 8']);
    // Back does not lead into the finished workout.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsNothing);
  });

  testWidgets('a workout without sets is not saved', (tester) async {
    await start(tester, 'push');
    await tap(tester, find.byTooltip('End workout'));
    expect(find.byType(WorkoutPage), findsNothing);
    expect(find.byType(WorkoutDonePage), findsNothing);
    expect(await services.workouts.running(), isNull);
    expect(await services.workouts.past(), hasLength(2));

    // Neither is one whose only set was removed, until it comes back.
    await begin(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    await tap(tester, icon(AppIcons.check).first);
    await tap(tester, 'Remove');
    await tap(tester, find.byTooltip('End workout'));
    expect(find.byType(WorkoutPage), findsNothing);
    expect(await services.workouts.past(), hasLength(2));
    await tap(tester, 'Undo');
    expect(await services.workouts.past(), hasLength(3));
  });

  testWidgets('the page at the end, counted by hand', (tester) async {
    await start(tester, 'legs');
    // 40 kg is a warm-up; 102.5 is better than 100, the rest is the same.
    for (final (weight, reps) in [('40', '10'), ('102.5', '8'), ('100', '8')]) {
      await tap(tester, 'Change the numbers');
      await type(tester, find.byType(TextField).first, weight);
      await type(tester, find.byType(TextField).last, reps);
      await tap(tester, 'Save set');
    }
    // 17:00 to 17:42.
    clock.now = clockOfToday().now;
    clock.forward(minutes: 42, seconds: 50);
    await tap(tester, find.byTooltip('End workout'));
    await tap(tester, 'Finish workout');
    expect(text('Done: Legs'), findsOneWidget);
    expect(text('42'), findsOneWidget);
    expect(text('2'), findsOneWidget);
    expect(text('1'), findsOneWidget);
    expect(text('102.5 kg × 8, last time 100 kg × 8'), findsOneWidget);
    expect(find.textContaining('AI'), findsNothing);

    // A wrong set can still be corrected.
    await tap(tester, 'Squat');
    await type(tester, find.byType(TextField).first, '100');
    await tap(tester, 'Save change');
    expect(text('0'), findsOneWidget);
    expect(setsOf(await newest()), ['40.0 × 10 w', '100.0 × 8', '100.0 × 8']);
  });

  testWidgets('a set that is there already is shown, not stored twice', (
    tester,
  ) async {
    await start(tester, 'push');
    await tap(tester, 'Change the numbers');
    await type(tester, find.byType(TextField).first, '90');
    // Meanwhile the notification logs the same set.
    await services.workouts.next(0, kilos(80, 8));
    await tap(tester, 'Save set');
    expect(
      text('This set was already saved: 80 kg × 8. Tap it to correct it.'),
      findsOneWidget,
    );
    expect(setsOf(await running()), ['80.0 × 8']);
    expect(icon(AppIcons.check), findsOneWidget);
  });

  testWidgets('sets from another part of the app are there when the app comes '
      'back', (tester) async {
    setPhone(tester);
    final folder = Directory.systemTemp.createTempSync('jolokilo');
    clock = clockOfToday();
    Future<AppServices> open() async => (await tester.runAsync(
      () => servicesIn(
        folder,
        factory: databaseFactoryFfiNoIsolate,
        now: clock.call,
      ),
    ))!;
    services = await open();
    final beside = await open();
    addTearDown(() async {
      await beside.database.close();
      await services.database.close();
      folder.deleteSync(recursive: true);
    });
    await services.database.write(fillWorkoutPlans);
    await startApp(tester, services: services);
    await begin(tester, 'push');

    // Not seen yet: the button still means the first set.
    await beside.workouts.next(0, kilos(80, 8));
    await tester.pumpAndSettle();
    expect(icon(AppIcons.check), findsNothing);
    await tap(tester, 'Save set: 80 kg × 8');
    expect(setsOf(await running()), ['80.0 × 8']);
    expect(icon(AppIcons.check), findsOneWidget);

    await beside.workouts.next(0, kilos(85, 8));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(text('85 kg × 8'), findsOneWidget);
    expect(text('Same again: 85 kg × 8'), findsOneWidget);
  });

  testWidgets('after Android ended the app the workout goes on where it was', (
    tester,
  ) async {
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    await tap(tester, 'Next exercise');
    await tap(tester, 'Overhead press');
    clock.forward(seconds: 30);
    await startApp(tester, services: services);
    await begin(tester, 'push');
    expect(text('Overhead press'), findsOneWidget);
    // 120 seconds, less three taps of 2 and the 30.
    expect(text('1:24'), findsOneWidget);
    expect(setsOf(await running()), ['80.0 × 8']);
    clock.forward(minutes: 5);
    await tester.pump(const Duration(seconds: 1));
    expect(text('The rest is over'), findsOneWidget);
  });

  testWidgets('starting: twice, while another one runs, without exercises', (
    tester,
  ) async {
    await start(tester, null);
    final page = tester.element(find.byType(TabsPage));
    startWorkout(page, 'push').ignore();
    startWorkout(page, 'push').ignore();
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage, skipOffstage: false), findsOneWidget);

    // One without sets is in nobody's way.
    await startApp(tester, services: services);
    await begin(tester, 'legs');
    expect(text('Squat'), findsOneWidget);
    await tap(tester, 'Same again: 100 kg × 8');
    await startApp(tester, services: services);
    // Two quick taps ask once.
    final tabs = tester.element(find.byType(TabsPage));
    startWorkout(tabs, 'push').ignore();
    startWorkout(tabs, 'push').ignore();
    await tester.pumpAndSettle();
    expect(text('You are still in a workout'), findsOneWidget);
    expect(
      text('“Legs” isn’t finished yet. Its sets are saved either way.'),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.byType(WorkoutPage), findsNothing);
    expect((await running()).workout.planName, 'Legs');
    await begin(tester, 'push');
    await tap(tester, 'Go on with it');
    expect(text('Squat'), findsOneWidget);
    expect((await running()).workout.planName, 'Legs');
    await tap(tester, find.byTooltip('End workout'));
    await tap(tester, 'Finish workout');
    await tap(tester, 'Done');
    await begin(tester, 'empty');
    expect(find.byType(WorkoutPage), findsNothing);
    expect(
      text('This plan has no exercises yet. Add one first.'),
      findsOneWidget,
    );
  });

  testWidgets('a very long word in the question stays whole', (tester) async {
    setPhone(tester, size: smallPhone, language: 'de', textScale: 2);
    (services, clock) = await openWorkouts(tester);
    await startApp(tester, services: services);
    askFirst(
      tester.element(find.byType(TabsPage)),
      title: 'Du bist noch in einem Training',
      text: '„Oberschenkelrückseitenkräftigungen“ ist noch nicht fertig.',
      yes: 'Zu dem Training',
    ).ignore();
    await lookAt(tester);
    expectNothingCutOff(tester);
  });

  testWidgets('a set that can’t be stored is said so, and nothing moves on', (
    tester,
  ) async {
    await start(tester, 'push');
    await services.database.write(
      (writer) => writer.sql(
        'CREATE TRIGGER full BEFORE INSERT ON logged_set '
        "BEGIN SELECT RAISE(ABORT, 'full'); END",
      ),
    );
    await tap(tester, 'Same again: 80 kg × 8');
    expect(
      text('That didn’t work, and nothing was changed. Please try again.'),
      findsOneWidget,
    );
    expect(text('Set 1 of 4'), findsOneWidget);
    expect(icon(AppIcons.check), findsNothing);
  });

  testWidgets('everything needed during a set is in the lower half', (
    tester,
  ) async {
    void expectLow(List<String> texts) {
      for (final it in texts) {
        expect(
          tester.getTopLeft(text(it)).dy,
          greaterThan(pictureSize.height / 2),
          reason: it,
        );
      }
    }

    await start(tester, 'push');
    const always = ['Exercise info', 'Next exercise', 'Change the numbers'];
    expectLow([...always, 'Same again: 80 kg × 8']);
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'Same again: 80 kg × 8');
      expectLow(always);
    }
    await tap(tester, 'Same again: 80 kg × 7');
    expectLow(['Next: Incline press', 'One more set', 'Other exercise']);
    await tap(tester, find.byTooltip('End workout'));
    expectLow(['Finish now?', 'Finish workout', 'Keep training']);
    await tap(tester, 'Finish workout');
    await tap(tester, 'Done');
    await services.workouts.remove((await newest()).workout.id);
    await begin(tester, 'home');
  });

  testWidgets('entering numbers for the first time, too', (tester) async {
    await start(tester, 'home', past: false);
    for (final it in ['Tap to enter kg', 'Repetitions', 'Enter weight']) {
      expect(
        tester.getTopLeft(text(it)).dy,
        greaterThan(pictureSize.height / 2),
        reason: it,
      );
    }
  });
}
