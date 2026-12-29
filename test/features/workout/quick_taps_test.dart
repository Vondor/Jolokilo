// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/data/workouts/workout_queries.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';
import 'package:jolokilo/features/exercises/exercise_page.dart';
import 'package:jolokilo/features/workout/change_set_page.dart';
import 'package:jolokilo/features/workout/rest/rest_page.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:jolokilo/widgets/app_page.dart';
import 'package:jolokilo/widgets/tap_guard.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'samples.dart';

/// A plan page as in the approved picture: "Start workout" lies where the big
/// button of the workout is.
class _Plan extends StatelessWidget {
  const _Plan();

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Plan',
    footer: [
      AppButton.primary(
        'Start workout',
        size: AppButtonSize.huge,
        onPressed: () => startWorkout(context, 'push'),
      ),
      AppButton.secondary('Something else', onPressed: () {}),
    ],
    children: const [],
  );
}

/// Quick taps on the real pages. A second tap must do nothing that the user
/// has not seen, and somebody who is only fast must not lose one.
void main() {
  late AppServices services;

  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  /// Without [rests] no rest covers the page of the workout after a set.
  Future<void> start(
    WidgetTester tester, {
    String? plan = 'push',
    bool rests = false,
  }) async {
    setPhone(tester);
    (services, _) = await openWorkouts(tester);
    await services.database.write(
      (it) => it.setSetting(restStartsSetting, '$rests'),
    );
    await startApp(tester, services: services);
    if (plan == null) return;
    startWorkout(tester.element(find.byType(TabsPage)), plan).ignore();
    await lookAt(tester);
  }

  /// Time as it passes on a phone, one picture after the other.
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    for (var left = milliseconds; left > 0; left -= 20) {
      await tester.pump(Duration(milliseconds: left < 20 ? left : 20));
    }
  }

  /// [times] taps on one place, [gap] milliseconds apart.
  Future<void> tapAt(
    WidgetTester tester,
    Offset place,
    int gap, {
    int times = 2,
  }) async {
    for (var i = 0; i < times; i++) {
      if (i > 0) await wait(tester, gap);
      await tester.tapAt(place);
    }
    await lookAt(tester);
  }

  Future<void> tap(WidgetTester tester, String what) async {
    await tester.tap(text(what).last);
    await lookAt(tester);
  }

  /// The page of the set that is saved.
  Future<void> openSaved(WidgetTester tester) async {
    await tester.tap(
      find.byWidgetPredicate(
        (it) => it is AppIcon && it.icon == AppIcons.check,
      ),
    );
    await lookAt(tester);
  }

  Future<WorkoutView> running() async => (await services.workouts.running())!;

  const gaps = [60, 120, 250, 400, 600, 900];

  for (final gap in gaps) {
    group('$gap ms apart:', () {
      testWidgets('"Change the numbers" only opens the page', (tester) async {
        await start(tester);
        final place = tester.getCenter(text('Change the numbers'));
        await tapAt(tester, place, gap);
        expect(find.byType(ChangeSetPage), findsOneWidget);
        expect((await running()).isEmpty, isTrue);
      });

      testWidgets('"Remove" does not end the workout', (tester) async {
        await start(tester);
        await tap(tester, 'Same again: 80 kg × 8');
        await openSaved(tester);
        await tapAt(tester, tester.getCenter(text('Remove')), gap);
        expect(find.byType(WorkoutPage), findsOneWidget);
        expect(text('Set 1 removed'), findsOneWidget);
        expect((await running()).isEmpty, isTrue);
      });

      testWidgets('"Start workout" stores no set', (tester) async {
        await start(tester, plan: null);
        await openPage(tester, const _Plan());
        await tapAt(tester, tester.getCenter(text('Start workout')), gap);
        expect(find.byType(WorkoutPage), findsOneWidget);
        expect((await running()).isEmpty, isTrue);
      });

      testWidgets('the cross does not close its own question', (tester) async {
        await start(tester);
        await tap(tester, 'Same again: 80 kg × 8');
        final cross = tester.getCenter(find.byTooltip('End workout'));
        await tapAt(tester, cross, gap);
        expect(text('Finish now?'), findsOneWidget);
      });

      for (final rests in [false, true]) {
        testWidgets('"Same again" stores one set, '
            '${rests ? 'then rests' : 'without a rest'}', (tester) async {
          await start(tester, rests: rests);
          final place = tester.getCenter(text('Same again: 80 kg × 8'));
          await tapAt(tester, place, gap);
          expect((await running()).setsDone, 1);
          expect(find.byType(RestPage), rests ? findsOneWidget : findsNothing);
        });
      }

      testWidgets('"Start the next set" stores no set', (tester) async {
        await start(tester, rests: true);
        await tap(tester, 'Same again: 80 kg × 8');
        final place = tester.getCenter(text('Start the next set'));
        await tapAt(tester, place, gap);
        expect(find.byType(RestPage), findsNothing);
        expect(find.byType(WorkoutPage), findsOneWidget);
        expect((await running()).setsDone, 1);
      });
    });
  }

  for (final gap in [60, 250, 500]) {
    testWidgets('"Save change" three times, $gap ms apart, stores no set', (
      tester,
    ) async {
      await start(tester);
      await tap(tester, 'Same again: 80 kg × 8');
      await openSaved(tester);
      final place = tester.getCenter(text('Save change'));
      await tapAt(tester, place, gap, times: 3);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect((await running()).setsDone, 1);
    });

    testWidgets('the last set twice, $gap ms apart, does not go on '
        'to the next exercise', (tester) async {
      await start(tester);
      for (var i = 0; i < 3; i++) {
        await tap(tester, 'Same again: 80 kg × 8');
      }
      final last = tester.getCenter(
        find.widgetWithText(AppButton, 'Change the numbers'),
      );
      await tapAt(tester, last - const Offset(0, 76), gap);
      expect((await running()).setsDone, 4);
      expect(text('Next: Incline press'), findsOneWidget);
    });
  }

  testWidgets('a fast user loses no tap', (tester) async {
    await start(tester);
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'Same again: 80 kg × 8');
    }
    await tester.tapAt(tester.getCenter(find.textContaining('Same')));
    await wait(tester, 600);
    // The next exercise, on the same place, then another button.
    await tester.tap(text('Next: Incline press'));
    await wait(tester, 600);
    expect(text('Incline press'), findsOneWidget);
    await tester.tap(text('Exercise info'));
    await wait(tester, 600);
    expect(find.byType(ExercisePage), findsOneWidget);
    await tester.tap(find.byTooltip('Back').last);
    await wait(tester, 600);
    expect(find.byType(ExercisePage), findsNothing);
    await tester.tap(find.byTooltip('End workout'));
    await wait(tester, 600);
    expect(text('Finish now?'), findsOneWidget);
    await tester.tap(text('Keep training'));
    await lookAt(tester);
    expect(find.byType(WorkoutPage), findsOneWidget);
  });

  testWidgets('a finger that moves scrolls a page that just opened, and a '
      'tap in the same moment does nothing', (tester) async {
    setPhone(tester, size: smallPhone);
    (services, _) = await openWorkouts(tester);
    await startApp(tester, services: services);
    startWorkout(tester.element(find.byType(TabsPage)), 'push').ignore();
    await tester.pumpAndSettle();
    await wait(tester, 1100);
    await tester.ensureVisible(text('Exercise info'));
    await tester.tap(text('Exercise info'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    ScrollPosition position() => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ExercisePage),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    expect(position().pixels, 0);
    final middle = tester.getCenter(find.byType(ExercisePage));
    await tester.tapAt(tester.getCenter(find.byTooltip('Back').last));
    final finger = await tester.startGesture(middle);
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(position().pixels, greaterThan(50));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.byType(ExercisePage), findsOneWidget);
  });

  testWidgets('ignored taps do not make the time longer', (tester) async {
    await start(tester);
    final place = tester.getCenter(text('Same again: 80 kg × 8'));
    await tester.tapAt(place);
    for (var i = 0; i < 9; i++) {
      await wait(tester, 100);
      await tester.tapAt(place);
    }
    expect((await running()).setsDone, 1);
    await wait(tester, 200);
    await tester.tapAt(place);
    await lookAt(tester);
    expect((await running()).setsDone, 2);
  });

  testWidgets('the arrow back works again after the short time', (
    tester,
  ) async {
    await start(tester, plan: null);
    await openPage(tester, const _Plan());
    await openPage(tester, const _Plan());
    final arrow = tester.getCenter(find.byTooltip('Back').last);
    await tester.tapAt(arrow);
    await wait(tester, 200);
    await tester.tapAt(arrow);
    await wait(tester, 400);
    expect(find.byType(_Plan), findsOneWidget);
    await tester.tapAt(arrow);
    await tester.pumpAndSettle();
    expect(find.byType(_Plan), findsNothing);
  });

  test('longer than a double tap, shorter than a second look', () {
    expect(TapGuard.everywhere.inMilliseconds, inInclusiveRange(400, 600));
  });
}
