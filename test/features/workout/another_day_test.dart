// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';
import 'package:jolokilo/features/more/more_page.dart';
import 'package:jolokilo/features/workout/rest/rest_page.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'samples.dart';

/// An unfinished workout: left open on purpose, or found again days later.
void main() {
  late AppServices services;
  late Clock clock;

  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  Future<void> tap(WidgetTester tester, Object what) async {
    final target = (what is String ? text(what) : what as Finder).last;
    await tester.ensureVisible(target);
    await lookAt(tester);
    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
  }

  Future<void> start(WidgetTester tester, String plan) async {
    startWorkout(tester.element(find.byType(TabsPage)), plan).ignore();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
  }

  Future<void> open(WidgetTester tester, {String language = 'en'}) async {
    setPhone(tester, language: language);
    (services, clock) = await openWorkouts(tester);
    await startApp(tester, services: services);
  }

  Future<WorkoutView> running() async => (await services.workouts.running())!;

  /// Android ends the app, and the user opens it again [days] later.
  Future<void> comeBack(WidgetTester tester, {required int days}) async {
    clock.forward(days: days);
    await startApp(tester, services: services);
  }

  /// The app stays in memory while the phone is used for something else.
  Future<void> wakeUp(WidgetTester tester) async {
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
    await tester.pump(const Duration(milliseconds: 1100));
  }

  testWidgets('the same plan on another day: finish the old one', (
    tester,
  ) async {
    await open(tester);
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    final old = (await running()).workout;
    await comeBack(tester, days: 3);
    await start(tester, 'push');
    expect(find.byType(WorkoutPage), findsNothing);
    expect(
      text(
        '“Push”, started on Tuesday, isn’t finished yet. Its sets are saved '
        'either way.',
      ),
      findsOneWidget,
    );
    await tap(tester, 'Finish it and start new');
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(text('Last time, 29 Dec 2026: 80 kg × 8'), findsOneWidget);
    expect((await running()).workout.started.day, '2027-01-01');
    await tap(tester, 'Same again: 80 kg × 8');
    expect((await running()).setsDone, 1);
    final finished = (await services.workouts.workout(old.id))!;
    expect(finished.setsDone, 1);
    expect(finished.workout.ended!.day, '2026-12-29');
  });

  testWidgets('the same plan on another day: go on, or neither', (
    tester,
  ) async {
    await open(tester);
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    final old = (await running()).workout.id;
    await comeBack(tester, days: 1);
    await start(tester, 'push');
    expect(find.textContaining('started yesterday'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.byType(WorkoutPage), findsNothing);
    expect((await running()).workout.id, old);
    await start(tester, 'push');
    await tap(tester, 'Go on with it');
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect((await running()).workout.id, old);
  });

  for (final way in ['Go on with it', 'Continue']) {
    testWidgets('after "$way" the phone can be locked and unlocked', (
      tester,
    ) async {
      await open(tester);
      await start(tester, 'push');
      await tap(tester, 'Same again: 80 kg × 8');
      await comeBack(tester, days: 1);
      if (way == 'Continue') {
        await tap(tester, way);
      } else {
        await start(tester, 'push');
        await tap(tester, way);
      }
      // Another exercise, never done: its numbers are typed on the page.
      await tap(tester, 'Next exercise');
      await tap(tester, 'Incline press');
      await tester.enterText(find.byType(EditableText).first, '62.5');
      await tester.pumpAndSettle();
      for (final minutes in [2, 90]) {
        clock.forward(minutes: minutes);
        await wakeUp(tester);
        expect(find.byType(WorkoutPage), findsOneWidget);
        expect(text('Save set: 62.5 kg × 10'), findsOneWidget);
      }
      // Forgotten once more: asked once more.
      clock.forward(days: 1);
      await wakeUp(tester);
      expect(find.byType(WorkoutPage), findsNothing);
      expect(text('Not finished yet'), findsOneWidget);
      // The numbers are still there when the user goes on after all.
      await tap(tester, 'Continue');
      await tap(tester, 'Save set: 62.5 kg × 10');
      final sets = (await running()).open!.sets;
      expect(sets.single.set.done.weightGrams, 62500);
    });
  }

  testWidgets('numbers typed on the page for a set are kept, too', (
    tester,
  ) async {
    await open(tester);
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    await leaveRest(tester);
    Future<void> type(String kilos) async {
      await tap(tester, 'Change the numbers');
      await tester.enterText(find.byType(EditableText).first, kilos);
      await tester.pumpAndSettle();
    }

    // Going back on purpose drops them, as ever.
    await type('90');
    await tester.binding.handlePopRoute();
    await lookAt(tester);
    expect(text('Same again: 80 kg × 8'), findsOneWidget);
    await type('85');
    clock.forward(days: 1);
    await wakeUp(tester);
    expect(find.byType(WorkoutPage), findsNothing);
    await tap(tester, 'Continue');
    expect((await running()).setsDone, 1);
    await tap(tester, 'Save set: 85 kg × 8');
    await leaveRest(tester);
    expect((await running()).setsDone, 2);
    // Only for that one set.
    expect(text('Same again: 85 kg × 8'), findsOneWidget);
  });

  for (final later in [true, false]) {
    testWidgets('a corrected set leaves no old number behind, later: $later', (
      tester,
    ) async {
      await open(tester);
      await start(tester, 'push');
      await tap(tester, 'Same again: 80 kg × 8');
      await leaveRest(tester);
      await tap(
        tester,
        find
            .byWidgetPredicate(
              (it) => it is AppIcon && it.icon == AppIcons.check,
            )
            .first,
      );
      await tester.enterText(find.byType(EditableText).first, '85');
      await tester.pumpAndSettle();
      await tap(tester, 'Save change');
      expect(text('Same again: 85 kg × 8'), findsOneWidget);
      if (later) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, 'Go on later');
      } else {
        clock.forward(days: 1);
        await wakeUp(tester);
      }
      expect(find.byType(WorkoutPage), findsNothing);
      await tap(tester, 'Continue');
      // Nobody typed 80 for the next set.
      expect(text('Same again: 85 kg × 8'), findsOneWidget);
      expect(find.textContaining('Save set'), findsNothing);
    });
  }

  testWidgets('without a set nothing is asked, and it has today’s date', (
    tester,
  ) async {
    await open(tester);
    await start(tester, 'push');
    await comeBack(tester, days: 3);
    await start(tester, 'push');
    expect(text('Same again: 80 kg × 8'), findsOneWidget);
    await tap(tester, 'Same again: 80 kg × 8');
    expect((await running()).workout.started.day, '2027-01-01');
    expect(await services.workouts.past(), hasLength(2));
  });

  testWidgets('on the same day it just goes on', (tester) async {
    await open(tester);
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    final old = (await running()).workout.id;
    clock.forward(hours: 3);
    await startApp(tester, services: services);
    await start(tester, 'push');
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect((await running()).workout.id, old);
  });

  testWidgets('an app that stayed open for days shows the first page', (
    tester,
  ) async {
    await open(tester);
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    expect(find.byType(RestPage), findsOneWidget);
    // A short look at something else changes nothing.
    clock.forward(seconds: 30);
    await wakeUp(tester);
    expect(find.byType(RestPage), findsOneWidget);
    clock.forward(days: 3);
    await wakeUp(tester);
    expect(find.byType(RestPage), findsNothing);
    expect(find.byType(WorkoutPage), findsNothing);
    expect(text('Not finished yet'), findsOneWidget);
    expect(find.textContaining('on Tuesday at'), findsOneWidget);
    expect((await running()).setsDone, 1);
  });

  testWidgets('leaves a workout open for the settings and comes back', (
    tester,
  ) async {
    await open(tester);
    await start(tester, 'push');
    await tap(tester, 'Same again: 80 kg × 8');
    await leaveRest(tester);
    await tap(tester, find.byTooltip('End workout'));
    await tap(tester, 'Go on later');
    expect(find.byType(WorkoutPage, skipOffstage: false), findsNothing);
    expect(text('Not finished yet'), findsOneWidget);
    await tap(tester, 'More');
    expect(find.byType(MorePage), findsOneWidget);
    await tap(tester, 'Settings');
    await tap(tester, find.byTooltip('Back'));
    await tap(tester, 'Train');
    final rest = (await running()).rest;
    expect(rest, isNotNull);
    await tap(tester, 'Continue');
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect((await running()).setsDone, 1);
    expect((await running()).rest!.setId, rest!.setId);
  });

  for (final (language, started) in [
    ('de', 'begonnen am Dienstag'),
    ('pl', 'rozpoczęty we wtorek'),
  ]) {
    testWidgets('the question fits in $language, small and large', (
      tester,
    ) async {
      setPhone(tester, size: smallPhone, language: language, textScale: 2);
      (services, clock) = await openWorkouts(tester);
      await startApp(tester, services: services);
      await startPlan(services, 'push');
      await services.workouts.next(0, kilos(80, 8));
      clock.forward(days: 3);
      await start(tester, 'push');
      expect(find.textContaining(', $started'), findsOneWidget);
      expectNothingCutOff(tester);
      await expectEverythingInReach(tester);
    });
  }
}
