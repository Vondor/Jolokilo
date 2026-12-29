// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/app.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/features/workout/rest/rest_page.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:jolokilo/platform/rest/rest_notice.dart';
import 'package:jolokilo/widgets/app_button.dart';

import '../../support/looks.dart';
import '../workout/samples.dart';
import 'samples.dart';

/// The rest in the open app: its page, the questions and what Android is told.
void main() {
  late AppServices services;
  late Clock clock;
  late PretendedSignal signal;

  /// Texts with numbers have spaces that don't break.
  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  /// Time goes on for the app and for its timers alike.
  Future<void> wait(WidgetTester tester, int seconds) async {
    clock.forward(seconds: seconds);
    await tester.pump(Duration(seconds: seconds));
    await tester.pumpAndSettle();
  }

  /// The clock stands still for this second.
  Future<void> tap(WidgetTester tester, String what) async {
    await tester.tap(text(what).last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
  }

  Future<void> start(WidgetTester tester, PretendedSignal pretended) async {
    signal = pretended;
    setPhone(tester);
    (services, clock) = await openWorkouts(tester, restSignal: signal);
    await startApp(tester, services: services);
    signal.news;
    startWorkout(tester.element(find.byType(TabsPage)), 'push').ignore();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
  }

  testWidgets('opens with the set, counts down, changes and ends', (
    tester,
  ) async {
    await start(tester, PretendedSignal());
    await tap(tester, 'Same again: 80 kg × 8');
    expect(find.byType(RestPage), findsOneWidget);
    expect(text('2:00'), findsOneWidget);
    expect(text('Next: set 2 of 4'), findsOneWidget);
    expect(signal.news, ['ends 17:02:00']);

    await wait(tester, 10);
    expect(text('1:50'), findsOneWidget);
    await tap(tester, '+ 30 s');
    expect(text('2:20'), findsOneWidget);
    await tap(tester, '− 30 s');
    await tap(tester, '− 30 s');
    expect(signal.news, ['ends 17:02:30', 'ends 17:02:00', 'ends 17:01:30']);
    expect(signal.shown!.words[RestWord.overTitle], 'Rest is over');

    await wait(tester, 70);
    expect(text('0:10'), findsOneWidget);
    expect(signal.news, isEmpty);
    await wait(tester, 10);
    expect(text('Rest is over'), findsOneWidget);
    expect(signal.news, ['over']);

    await tap(tester, 'Start the next set');
    expect(find.byType(RestPage), findsNothing);
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(text('Rest'), findsNothing);
    expect(signal.news, ['clear']);
  });

  testWidgets('going back lets it run, a tap on the line opens it again', (
    tester,
  ) async {
    await start(tester, PretendedSignal());
    await tap(tester, 'Same again: 80 kg × 8');
    await leaveRest(tester);
    expect(find.byType(RestPage), findsNothing);
    await tap(tester, '2:00');
    expect(find.byType(RestPage), findsOneWidget);
    expect(signal.news, ['ends 17:02:00'], reason: 'told once');
  });

  testWidgets('taking the last seconds off needs no signal', (tester) async {
    await start(tester, PretendedSignal());
    await tap(tester, 'Same again: 80 kg × 8');
    await wait(tester, 100);
    signal.news;
    await tap(tester, '− 30 s');
    expect(text('Rest is over'), findsOneWidget);
    expect(signal.news, ['clear']);
    await tap(tester, '+ 30 s');
    expect(signal.news, ['ends 17:02:10']);
  });

  testWidgets('leads to the next exercise after the last set', (tester) async {
    await start(tester, PretendedSignal());
    for (var i = 0; i < 3; i++) {
      await services.workouts.next(0, kilos(80, 8));
    }
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1100));
    await tap(tester, 'Same again: 80 kg × 7');
    expect(text('Next: Incline press, set 1 of 3'), findsOneWidget);
    await tap(tester, 'Start the next set');
    expect(text('Push, exercise 2 of 5'), findsOneWidget);
  });

  for (final (bars, padding) in [
    ('no bars', FakeViewPadding.zero),
    ('bars', const FakeViewPadding(top: 24, bottom: 48)),
  ]) {
    for (final (what, language) in [
      for (final what in ['same', 'next', 'extra'])
        for (final language in languages) (what, language),
    ]) {
      testWidgets('smallest phone, $bars, $language, $what exercise: '
          'the next numbers are in sight', (tester) async {
        setPhone(tester, size: const Size(320, 568), language: language);
        tester.view
          ..padding = padding
          ..viewPadding = padding;
        (services, clock) = await openWorkouts(tester);
        await startApp(tester, services: services);
        final view = await startPlan(services, 'push');
        if (what == 'extra') {
          final id = await services.workouts.addExercise(
            view.workout.id,
            'squat',
            nameOf: (_) => 'Squat',
          );
          expect(id, isNotNull);
          await services.workouts.next(5, kilos(100, 8));
        } else {
          for (var i = 0; i < (what == 'next' ? 4 : 1); i++) {
            await services.workouts.next(0, kilos(80, 8));
          }
        }
        final page = tester.element(find.byType(TabsPage));
        AppRoute.rest.open<void>(page, argument: view.workout.id).ignore();
        await lookAt(tester);
        final numbers = find.textContaining('kg');
        final buttons = find.byType(AppButton);
        expect(numbers, findsOneWidget);
        expect(
          tester.getBottomLeft(numbers).dy,
          lessThanOrEqualTo(tester.getTopLeft(buttons.first).dy),
        );
        expectNothingCutOff(tester);
      });
    }
  }

  testWidgets('a set from the notification is seen at once', (tester) async {
    await start(tester, PretendedSignal());
    await tap(tester, 'Same again: 80 kg × 8');
    // Another connection, as the buttons have.
    final before = signal.shown!;
    await services.workouts.log(
      before.done!.workoutExerciseId,
      place: before.done!.place,
      entry: SetEntry(kilos(80, 8)),
    );
    signal.onChanged!();
    await tester.pumpAndSettle();
    expect(text('Next: set 3 of 4'), findsOneWidget);
  });

  testWidgets('the end of the workout ends the signal', (tester) async {
    await start(tester, PretendedSignal());
    await tap(tester, 'Same again: 80 kg × 8');
    signal.news;
    await finishRunning(services);
    await tester.pumpAndSettle();
    expect(signal.news, ['clear']);
    expect(find.byType(RestPage), findsNothing);
  });

  testWidgets('the two switches in the settings', (tester) async {
    await start(tester, PretendedSignal());
    final settings = tester
        .widget<JolokiloApp>(find.byType(JolokiloApp))
        .settings;
    await settings.setRestVibrates(false);
    await settings.setRestStarts(false);
    await services.database.write(
      (it) => it.setSetting('rest_starts_by_itself', 'false'),
    );
    await tester.pumpAndSettle();
    expect(text('Start the rest'), findsNothing);
    signal.news;
    await tap(tester, 'Same again: 80 kg × 8');
    expect(find.byType(RestPage), findsNothing);
    expect(signal.news, isEmpty);
    await wait(tester, 20);
    await tap(tester, 'Start the rest');
    expect(find.byType(RestPage), findsOneWidget);
    expect(signal.news, ['ends 17:02:20']);
    expect(signal.shown!.vibrates, isFalse);
  });

  group('the questions', () {
    testWidgets('come at the first rest, not before, and only once', (
      tester,
    ) async {
      await start(
        tester,
        PretendedSignal(notifications: false, exact: false, canAsk: true),
      );
      expect(text('Want a signal when the rest is over?'), findsNothing);
      await tap(tester, 'Same again: 80 kg × 8');
      expect(signal.news, ['ends 17:02:00']);
      await tap(tester, 'Yes, tell me');
      expect(signal.news, ['asks for notifications']);
      await tap(tester, 'Show me the switch');
      expect(signal.news, ['asks for exact time']);
      expect(find.byType(RestPage), findsOneWidget);
      expect(find.textContaining('Keep the screen on'), findsNothing);

      // Switched off again later in Android's settings.
      signal
        ..notifications = false
        ..exact = false;
      await tap(tester, 'Start the next set');
      await tap(tester, 'Same again: 80 kg × 8');
      expect(text('Rest'), findsWidgets);
      expect(text('Want a signal when the rest is over?'), findsNothing);
    });

    testWidgets('after a no the timer works on and vibrates by itself', (
      tester,
    ) async {
      final vibrated = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method.startsWith('HapticFeedback')) {
            vibrated.add(call.arguments);
          }
          return null;
        },
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await start(
        tester,
        PretendedSignal(notifications: false, exact: false, canAsk: true),
      );
      await tap(tester, 'Same again: 80 kg × 8');
      await tap(tester, 'No, thanks');
      // The second question would make no sense now.
      expect(text('Should the signal be on time?'), findsNothing);
      expect(
        find.textContaining('Without notifications, you’ll only notice'),
        findsOneWidget,
      );
      expect(find.textContaining('may be late'), findsNothing);
      expect(signal.news, ['ends 17:02:00']);
      await wait(tester, 121);
      expect(text('Rest is over'), findsOneWidget);
      expect(vibrated, hasLength(1));
      expect(signal.news, isEmpty);
    });

    testWidgets('after a no to the exact time only that is missing', (
      tester,
    ) async {
      await start(tester, PretendedSignal(exact: false));
      await tap(tester, 'Same again: 80 kg × 8');
      await tap(tester, 'No, late is fine');
      expect(
        text('Keep the screen on, or the signal may be late.'),
        findsOneWidget,
      );
    });

    testWidgets('a rest that is gone meanwhile closes the page after them', (
      tester,
    ) async {
      await start(tester, PretendedSignal(exact: false));
      await tap(tester, 'Same again: 80 kg × 8');
      await services.workouts.endRest(signal.shown!.workoutId);
      await tester.pumpAndSettle();
      expect(text('Should the signal be on time?'), findsOneWidget);
      await tap(tester, 'No, late is fine');
      expect(find.byType(RestPage), findsNothing);
      expect(find.byType(WorkoutPage), findsOneWidget);
    });
  });
}
