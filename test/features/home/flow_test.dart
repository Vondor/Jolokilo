// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/data/history/history_queries.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/features/cardio/cardio_page.dart';
import 'package:jolokilo/features/history/history_page.dart';
import 'package:jolokilo/features/history/past_workout_page.dart';
import 'package:jolokilo/features/home/first_start_page.dart';
import 'package:jolokilo/features/plans/plan_page.dart';
import 'package:jolokilo/features/plans/plans_page.dart';
import 'package:jolokilo/features/workout/rest/rest_page.dart';
import 'package:jolokilo/features/workout/workout_done_page.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import '../rest/samples.dart';
import 'samples.dart';

/// From the first start to the end of a workout and back to it later: only
/// through what the user sees, on a real database.
void main() {
  late AppServices services;
  late Clock clock;
  late int taps;
  late WidgetTester shown;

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
    taps++;
    await tester.pumpAndSettle();
    clock.forward(seconds: 2);
    await tester.pump(const Duration(milliseconds: 1100));
  }

  Future<void> open(
    WidgetTester tester, {
    bool isNew = false,
    PretendedSignal? signal,
  }) async {
    setPhone(tester);
    taps = 0;
    if (isNew) {
      clock = Clock(evening(29));
      services = await openServices(
        tester,
        now: clock.call,
        restSignal: signal,
      );
    } else {
      (services, clock) = await openSplit(tester, restSignal: signal);
    }
    await startApp(tester, services: services);
  }

  /// The large name in the green box.
  void expectNext(String line, String name) {
    expect(text(line), findsOneWidget);
    expect(
      shown.getTopLeft(text(name).first).dy,
      inExclusiveRange(shown.getTopLeft(text(line)).dy, 200),
    );
  }

  Future<List<String>> bench(String workoutId) async => [
    for (final it in (await services.workouts.workout(
      workoutId,
    ))!.exercises.first.sets)
      '${it.set.done.weightGrams! ~/ 1000} × ${it.set.done.reps}',
  ];

  Finder back() => find.byTooltip('Back');

  testWidgets('first start: few taps to the first set, then a whole workout, '
      'and the next plan is the one after it', (tester) async {
    shown = tester;
    final signal = PretendedSignal(
      notifications: false,
      exact: false,
      canAsk: true,
    );
    await open(tester, isNew: true, signal: signal);
    expect(find.byType(FirstStartPage), findsOneWidget);
    expect(find.byType(TabsPage), findsNothing);
    expect(find.text('I have a backup'), findsOneWidget);

    await tap(tester, 'Make my first plan');
    await tap(tester, 'Push, pull, legs');
    expect(find.byType(FirstStartPage), findsNothing);
    expectNext('Next in Push, pull, legs', 'Push');
    expect(text('Past workouts'), findsNothing);
    await tap(tester, 'Start workout');
    await tap(tester, 'Enter weight');
    tester.testTextInput.enterText('40');
    await tester.pumpAndSettle();
    await tap(tester, find.textContaining('Save set'));
    final view = (await services.workouts.running())!;
    expect(view.setsDone, 1);
    expect(taps, 5);
    expect(taps, lessThanOrEqualTo(8));
    // The first rest asks, and only the first.
    expect(find.byType(RestPage), findsOneWidget);
    await tap(tester, 'Yes, tell me');
    await tap(tester, 'Show me the switch');

    for (final (index, it) in view.exercises.indexed) {
      for (var set = index == 0 ? 1 : 0; set < it.setsPlanned!; set++) {
        // Leads to the next exercise as well.
        await tap(tester, 'Start the next set');
        expect(text(it.exercise.exerciseName), findsOneWidget);
        if (set == 0) {
          await tap(tester, 'Enter weight');
          tester.testTextInput.enterText('20');
          await tester.pumpAndSettle();
        }
        await tap(
          tester,
          find.textContaining(set == 0 ? 'Save set' : 'Same again'),
        );
      }
    }
    expect(find.byType(RestPage), findsNothing, reason: 'nothing follows');
    await tap(tester, 'Finish workout');
    expect(signal.shown, isNull);
    expect(find.byType(WorkoutDonePage), findsOneWidget);
    await tap(tester, 'Done');
    expect(find.byType(TabsPage), findsOneWidget);
    expectNext('Next in Push, pull, legs', 'Pull');
    expect(find.textContaining('last done today'), findsOneWidget);
    expect(text('Last one: Push, today'), findsOneWidget);
  });

  testWidgets('an unfinished workout comes first: continue, then finish it '
      'here', (tester) async {
    shown = tester;
    await open(tester);
    await leaveUnfinished(services, clock);
    await tester.pumpAndSettle();
    expectNext('Not finished yet', 'Push');
    expect(text('6 of 16 sets done, last one at 5:40 PM'), findsOneWidget);
    expect(text('Start workout'), findsNothing);

    await tap(tester, 'Continue');
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(text('Incline press'), findsOneWidget);
    await tap(tester, 'Same again: 60 kg × 10');
    // Back from the rest, then from the workout.
    expect(find.byType(RestPage), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.binding.handlePopRoute();
      await lookAt(tester);
    }
    await tap(tester, 'Keep training');
    expect(find.byType(WorkoutPage), findsOneWidget);
    // The app is closed and opened again on the next day.
    clock.forward(days: 1);
    await startApp(tester, services: services);
    expect(
      text('7 of 16 sets done, last one yesterday at 6:00 PM'),
      findsOneWidget,
    );
    await tap(tester, 'Finish it here');
    expect(find.byType(WorkoutDonePage), findsOneWidget);
    await tap(tester, 'Done');
    expect(await services.workouts.running(), isNull);
    expectNext('Next in Push Pull Legs', 'Pull');
    expect(text('Last one: Push, yesterday'), findsOneWidget);
  });

  testWidgets('an unfinished workout with a running rest: the notification '
      'stores a set while home is open, continue shows the rest', (
    tester,
  ) async {
    shown = tester;
    final signal = PretendedSignal();
    await open(tester, signal: signal);
    await leaveUnfinished(services, clock);
    // The rest of the last set is long over; this one still runs.
    await services.workouts.next(1, kilos(60, 10));
    // Android has ended the app, and the user taps the notification.
    await startApp(tester, services: services);
    expect(find.byType(RestPage), findsNothing);
    expect(text('7 of 16 sets done, last one at 6:00 PM'), findsOneWidget);
    expect(signal.shown!.ends, clock.now.utc.add(const Duration(minutes: 2)));

    // "Done, same again", pulled down over the home screen.
    clock.forward(seconds: 30);
    final done = signal.shown!.done!;
    await services.workouts.log(
      done.workoutExerciseId,
      place: done.place,
      entry: SetEntry(kilos(done.weightGrams! ~/ 1000, done.reps!)),
      from: LoggedFrom.notification,
    );
    signal.onChanged!();
    await tester.pumpAndSettle();
    expect(text('8 of 16 sets done, last one at 6:00 PM'), findsOneWidget);

    clock.forward(seconds: 20);
    await tap(tester, 'Continue');
    expect(find.byType(WorkoutPage), findsOneWidget);
    clock.forward(seconds: 8);
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, '1:30');
    expect(find.byType(RestPage), findsOneWidget);
    await tap(tester, 'Start the next set');
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(signal.shown, isNull);

    // Finished from the home screen in the middle of a rest: no signal.
    await services.workouts.next(2, kilos(45, 8));
    await startApp(tester, services: services);
    expect(signal.shown, isNotNull);
    await tap(tester, 'Finish it here');
    expect(find.byType(WorkoutDonePage), findsOneWidget);
    expect(signal.shown, isNull);
  });

  testWidgets('a workout without a set is not in the way', (tester) async {
    shown = tester;
    await open(tester);
    await tap(tester, 'Start workout');
    expect(text('Squat'), findsOneWidget);
    await startApp(tester, services: services);
    expectNext('Next in Push Pull Legs', 'Legs');
    await tap(tester, 'Push');
    expect(find.byType(PlanPage), findsOneWidget);
    await tap(tester, 'Start workout');
    expect(text('Bench press'), findsOneWidget);
    expect((await services.workouts.running())!.workout.planName, 'Push');
  });

  testWidgets('cardio: last values, another activity, undo, correct, bin', (
    tester,
  ) async {
    shown = tester;
    await open(tester);
    await tap(tester, 'Cardio');
    expect(find.text('35'), findsOneWidget);
    expect(find.text('5.2'), findsOneWidget);
    // Never done: the time stays, the distance is not known.
    await tap(tester, 'Swimming');
    expect(find.text('35'), findsOneWidget);
    expect(find.text('5.2'), findsNothing);
    await tap(tester, 'Running');
    expect(find.text('5.2'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Time: more'));
    await tap(tester, find.bySemanticsLabel('Distance: more'));
    // From now on the numbers are the user's own.
    await tap(tester, 'Walking');
    expect(find.text('36'), findsOneWidget);
    expect(find.text('5.3'), findsOneWidget);
    await tap(tester, 'Save');
    expect(find.byType(CardioPage), findsNothing);
    expect(text('Saved: Walking, 5.3 km, 36 min'), findsOneWidget);
    expect(text('Last one: Walking, today'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(text('Last one: Pull, on Sunday'), findsOneWidget);

    await tap(tester, 'Past workouts');
    await tap(tester, '5.2 km, 35 min');
    expect(find.byType(CardioPage), findsOneWidget);
    expect(text('Friday, 25 Dec'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Time: less'));
    await tap(tester, 'Save change');
    expect(text('5.2 km, 34 min'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(text('5.2 km, 35 min'), findsOneWidget);
    await tap(tester, '5.2 km, 35 min');
    await tap(tester, 'Move to the bin');
    expect(find.byType(HistoryPage), findsOneWidget);
    expect(text('Running'), findsNothing);
    expect(text('Running, 25 Dec is in the bin'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(text('Running'), findsOneWidget);
  });

  testWidgets('cardio: without a time nothing can be saved', (tester) async {
    shown = tester;
    await open(tester);
    await tap(tester, 'Cardio');
    for (final typed in ['', '0']) {
      await tap(tester, find.byType(TextField).first);
      tester.testTextInput.enterText(typed);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('35'), findsNothing);
      await tap(tester, 'Save');
      expect(find.byType(CardioPage), findsOneWidget);
    }
    expect(await services.database.read.history(), hasLength(5));
    await tap(tester, find.byType(TextField).first);
    tester.testTextInput.enterText('20');
    await tester.pumpAndSettle();
    await tap(tester, 'Save');
    expect(text('Saved: Running, 5.2 km, 20 min'), findsOneWidget);
  });

  testWidgets('undoing a correction brings note and warm-up mark back', (
    tester,
  ) async {
    shown = tester;
    await open(tester);
    final id = await pushWithNotes(services);
    Future<List<(int?, int?, bool?, String?)>> sets() async => [
      for (final it in (await services.workouts.workout(
        id,
      ))!.exercises.first.sets)
        (
          it.set.done.weightGrams,
          it.set.done.reps,
          it.set.warmupByUser,
          it.set.note,
        ),
    ];
    final before = await sets();
    expect(before.take(2), [
      (42500, 12, true, null),
      (82500, 10, null, 'Elbows in'),
    ]);
    await tap(tester, 'Past workouts');
    await tap(tester, 'Push');

    await tap(tester, find.bySemanticsLabel(RegExp('^Warm-up, 42.5.kg')));
    await tap(tester, 'This was a warm-up');
    await tap(tester, 'Save change');
    expect((await sets()).first.$3, isNot(true));
    await tap(tester, 'Undo');
    expect(await sets(), before);

    await tap(tester, find.bySemanticsLabel(RegExp('^Set 1, 82.5.kg')));
    await tap(tester, 'Change the note');
    tester.testTextInput.enterText('');
    await tap(tester, 'Done');
    await tap(tester, 'Save change');
    expect((await sets())[1].$4, isNull);
    await tap(tester, 'Undo');
    expect(await sets(), before);
  });

  testWidgets('a workout continued the next day says no time', (tester) async {
    shown = tester;
    await open(tester);
    await leaveUnfinished(services, clock);
    clock.forward(days: 1);
    await services.workouts.next(1, kilos(60, 10));
    await tester.pumpAndSettle();
    await tap(tester, 'Finish it here');
    expect(find.byType(WorkoutDonePage), findsOneWidget);
    expect(find.textContaining('minute'), findsNothing);
    await tap(tester, 'Done');
    await tap(tester, 'Past workouts');
    expect(text('7 sets'), findsOneWidget);
    await tap(tester, '7 sets');
    expect(text('Tuesday, 29 Dec'), findsOneWidget);
  });

  testWidgets('a past workout: every set can be corrected and removed, and '
      'all of it moved to the bin, each with undo', (tester) async {
    shown = tester;
    await open(tester);
    await tap(tester, 'Past workouts');
    await tap(tester, 'Push');
    expect(find.byType(PastWorkoutPage), findsOneWidget);
    for (final name in [
      'Bench press',
      'Incline press',
      'Overhead press',
      'Side raise',
      'Triceps pushdown',
    ]) {
      expect(text(name), findsOneWidget);
    }
    final id = (await services.workouts.past())
        .firstWhere((it) => it.workout.planId == 'push')
        .workout
        .id;
    Finder set(int number) =>
        find.bySemanticsLabel(RegExp('^Set $number, 80.kg × ')).first;

    await tap(tester, set(2));
    await tap(tester, find.bySemanticsLabel('Repetitions: more'));
    await tap(tester, 'Save change');
    expect(await bench(id), ['80 × 8', '80 × 9', '80 × 8', '80 × 8']);
    expect(text('80 kg × 9'), findsOneWidget);
    expect(text('Set 2 is changed'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(await bench(id), ['80 × 8', '80 × 8', '80 × 8', '80 × 8']);

    // Looking without a change says nothing.
    await tap(tester, set(2));
    await tap(tester, back());
    expect(find.textContaining('is changed'), findsNothing);

    await tap(tester, set(3));
    await tap(tester, find.textContaining('Remove'));
    expect(await bench(id), hasLength(3));
    await tap(tester, 'Undo');
    expect(await bench(id), hasLength(4));

    await tap(tester, 'Move to the bin');
    expect(find.byType(HistoryPage), findsOneWidget);
    expect(text('Push'), findsNothing);
    expect(text('Push, 24 Dec is in the bin'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(text('Push'), findsOneWidget);
    expect(await bench(id), hasLength(4));

    // The home screen follows: without Pull, Legs was the last one.
    await tap(tester, 'Pull');
    await tap(tester, 'Move to the bin');
    await tap(tester, back());
    expectNext('Next in Push Pull Legs', 'Push');
  });

  testWidgets('everything finished can be reached from the tabs', (
    tester,
  ) async {
    shown = tester;
    await open(tester);
    await tap(tester, find.byTooltip('Plans and folders'));
    expect(find.byType(PlansPage), findsOneWidget);
    await tap(tester, back());
    for (final (tab, tapsOn) in [
      ('Muscles', null),
      ('Progress', null),
      ('More', 'Settings'),
    ]) {
      await tap(tester, tab);
      if (tapsOn != null) expect(text(tapsOn), findsWidgets);
    }
    expect(find.textContaining('backup'), findsNothing);
    expect(find.textContaining('AI'), findsNothing);
  });

  testWidgets('after midnight "today" becomes "yesterday"', (tester) async {
    shown = tester;
    await open(tester, isNew: false);
    await train(services, clock, 'legs');
    await tester.pumpAndSettle();
    expect(text('Last one: Legs, today'), findsOneWidget);
    // The phone lies there until five past midnight, by its own clock.
    clock.now = Moment(DateTime.utc(2026, 12, 29, 23, 5), offsetMinutes: 60);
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
    expect(text('Last one: Legs, yesterday'), findsOneWidget);
    expect(
      (await services.database.read.history()).first.when.day,
      '2026-12-29',
    );
  });

  testWidgets('a second quick tap never does anything', (tester) async {
    shown = tester;
    await open(tester, isNew: true);
    Future<void> twice(Object what) async {
      final place = tester.getCenter(
        what is String ? text(what).last : what as Finder,
      );
      await tester.tapAt(place);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 1100));
    }

    await twice('Make my first plan');
    await twice('Upper and lower body');
    expect(find.byType(TabsPage), findsOneWidget);
    expect(await services.workouts.running(), isNull);
    await twice('Cardio');
    expect(find.byType(CardioPage), findsOneWidget);
    await twice('Save');
    expect(find.byType(TabsPage), findsOneWidget);
    expect(await services.database.read.history(), hasLength(1));
    await twice('Past workouts');
    await twice('Running');
    await twice('Move to the bin');
    expect(find.byType(HistoryPage), findsOneWidget);
    expect(await services.database.read.history(), isEmpty);
  });
}
