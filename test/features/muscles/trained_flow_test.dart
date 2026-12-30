// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/muscles/limits_store.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';
import 'package:jolokilo/features/muscles/limits_page.dart';
import 'package:jolokilo/features/muscles/muscle_page.dart';
import 'package:jolokilo/pictures/body_picture.dart';
import 'package:jolokilo/pictures/muscle.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'muscles_looks_test.dart' show openMuscles;
import 'sample_split.dart';
import 'sample_training.dart';

var _now = tuesday;
var _askedForNow = 0;

/// Moves the clock and lets the same time pass in the app.
Future<void> _wait(WidgetTester tester, Duration time) async {
  _now = Moment(_now.utc.add(time), offsetMinutes: _now.offsetMinutes);
  await tester.pump(time);
  await tester.pumpAndSettle();
}

Future<void> _background(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
}

Future<void> _comeBack(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

/// 30 Dec 2026, 23:59:30 in Berlin. After midnight the older of the two
/// workouts with the chest is 7 days ago.
final _beforeMidnight = Moment(
  DateTime.utc(2026, 12, 30, 22, 59, 30),
  offsetMinutes: 60,
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await lookAt(tester);
}

Finder get _reallyTrained => find
    .descendant(
      of: find.byType(AppSegments<bool>),
      matching: find.byType(InkWell),
    )
    .last;

Future<AppServices> _open(
  WidgetTester tester, {
  Future<void> Function(Writer writer) fill = fillTraining,
  Moment? now,
}) async {
  _now = now ?? tuesday;
  final services = await openServices(
    tester,
    fill: fill,
    now: () {
      _askedForNow++;
      return _now;
    },
  );
  await startApp(tester, services: services);
  await openMuscles(tester);
  await _tap(tester, _reallyTrained);
  return services;
}

MuscleMark? _mark(WidgetTester tester, Muscle muscle) =>
    tester.widget<BodyPicture>(find.byType(BodyPicture)).marks[muscle];

/// The middle of the chest on the picture.
Offset _chest(WidgetTester tester) {
  final picture = tester.getRect(find.byType(BodyPicture));
  return picture.topLeft + Offset(picture.width * 0.21, picture.height * 0.205);
}

Future<void> _openChest(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(BodyPicture));
  await tester.pumpAndSettle();
  await tester.tapAt(_chest(tester));
  await lookAt(tester);
  expect(find.byType(MusclePage), findsOneWidget);
}

Future<void> _openLimits(WidgetTester tester) async {
  await _openChest(tester);
  await _tap(tester, find.text('Change my limits'));
  expect(find.byType(LimitsPage), findsOneWidget);
}

Future<void> _type(WidgetTester tester, int field, String text) async {
  await tester.enterText(find.byType(TextField).at(field), text);
  await tester.pumpAndSettle();
}

Future<SetLimits> _stored(AppServices services) async =>
    (await services.database.muscleLimits()).forAll;

bool _canSave(WidgetTester tester) =>
    tester
        .widget<AppButton>(
          find.byWidgetPredicate((it) => it is AppButton && it.label == 'Save'),
        )
        .onPressed !=
    null;

void main() {
  testWidgets('7 and 14 days, and back to the plans', (tester) async {
    await _open(tester);
    expect(_mark(tester, Muscle.chest), MuscleMark.enough);
    expect(_mark(tester, Muscle.lats), MuscleMark.little);
    expect(find.text('Pull and Legs only once in 7 days'), findsOneWidget);

    await _tap(tester, find.text('Last 14 days'));
    expect(find.text('Less often than you wanted'), findsOneWidget);
    await _openChest(tester);
    expect(find.text('Last 14 days, average per week'), findsOneWidget);
    expect(find.text('sets a week'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await lookAt(tester);

    await _tap(tester, find.text('Planned'));
    expect(find.text('Counted: each plan twice a week'), findsOneWidget);
    expect(find.text('Last 7 days'), findsNothing);
  });

  testWidgets('a new day is noticed when the app comes back', (tester) async {
    await _open(tester);
    // The two workouts with the chest were 1 and 5 days ago.
    Future<void> comeBack({required int days}) async {
      _now = Moment(
        tuesday.utc.add(Duration(days: days)),
        offsetMinutes: tuesday.offsetMinutes,
      );
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    await comeBack(days: 2);
    expect(_mark(tester, Muscle.chest), MuscleMark.little);
    await comeBack(days: 6);
    expect(find.text('No muscle trained in the last 7 days'), findsOneWidget);
    expect(_mark(tester, Muscle.chest), MuscleMark.notTrained);
  });

  testWidgets('midnight is noticed while the app is open', (tester) async {
    await _open(tester, now: _beforeMidnight);
    await _wait(tester, const Duration(seconds: 29));
    expect(_mark(tester, Muscle.chest), MuscleMark.enough);
    await _openChest(tester);
    expect(find.text('2 workouts'), findsNWidgets(2));
    await _wait(tester, const Duration(seconds: 2));
    expect(find.text('2 workouts'), findsNothing);
    expect(find.text('1 workout'), findsNWidgets(2));
    await tester.binding.handlePopRoute();
    await lookAt(tester);
    expect(_mark(tester, Muscle.chest), MuscleMark.little);
    // And the next one, when the newer workout is 7 days ago, too.
    for (var hour = 0; hour < 4 * 24; hour++) {
      await _wait(tester, const Duration(hours: 1));
    }
    expect(_mark(tester, Muscle.chest), MuscleMark.notTrained);
  });

  testWidgets('no clock runs in the background', (tester) async {
    await _open(tester, now: _beforeMidnight);
    await _background(tester);
    final asked = _askedForNow;
    await _wait(tester, const Duration(hours: 5));
    expect(_askedForNow, asked);
    await _comeBack(tester);
    expect(_mark(tester, Muscle.chest), MuscleMark.little);
  });

  testWidgets('another time zone or summer time moves midnight', (
    tester,
  ) async {
    // 18:00 in Berlin; the phone notices the zone where it is 02:00 already.
    await _open(
      tester,
      now: Moment(DateTime.utc(2026, 12, 30, 17), offsetMinutes: 60),
    );
    expect(_mark(tester, Muscle.chest), MuscleMark.enough);
    _now = Moment(_now.utc, offsetMinutes: 9 * 60);
    await _wait(tester, const Duration(hours: 1));
    expect(_mark(tester, Muscle.chest), MuscleMark.little);
  });

  testWidgets('a clock that was ahead and is set right', (tester) async {
    await _open(
      tester,
      now: Moment(DateTime.utc(2027, 3, 29, 17), offsetMinutes: 60),
    );
    expect(_mark(tester, Muscle.chest), MuscleMark.notTrained);
    await _background(tester);
    _now = tuesday;
    await _comeBack(tester);
    expect(_mark(tester, Muscle.chest), MuscleMark.enough);
  });

  testWidgets('sets for muscles that are not on the page are no break', (
    tester,
  ) async {
    await _open(
      tester,
      fill: (writer) async {
        await fillSplit(writer);
        await fillOthers(writer);
      },
    );
    expect(
      find.text('None of these muscles trained in the last 7 days'),
      findsOneWidget,
    );
    expect(find.textContaining('A break is fine'), findsNothing);
  });

  testWidgets('the running workout shows up at once', (tester) async {
    final services = await _open(tester, fill: fillSplit);
    expect(find.text('Nothing trained yet'), findsOneWidget);
    await services.database.write(
      (writer) =>
          logWorkout(writer, daysBefore(0), {'press': 1}, isRunning: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nothing trained yet'), findsNothing);
    expect(_mark(tester, Muscle.chest), MuscleMark.little);
    expect(find.text('Push, Pull and Legs not once in 7 days'), findsOneWidget);
    await _openChest(tester);
    expect(find.text('set'), findsOneWidget);
    expect(find.text('1 workout'), findsOneWidget);
    expect(find.text('1 set'), findsOneWidget);
  });

  testWidgets('names what was missed if every plan was done', (tester) async {
    await _open(
      tester,
      fill: (writer) async {
        await fillSplit(writer, timesOfAll: 1);
        for (final (days, plan, exercise) in [
          (1, 'push', 'press'),
          (2, 'pull', 'rowing'),
          (3, 'legs', 'legs_all'),
        ]) {
          await logWorkout(writer, daysBefore(days), {exercise: 5}, plan: plan);
        }
      },
    );
    expect(
      find.text(
        'Not trained: abs, side abs, lower back, inner thighs and calves',
      ),
      findsOneWidget,
    );
  });

  testWidgets('names the exercises that are not checked yet', (tester) async {
    await _open(
      tester,
      fill: (writer) async {
        await fillSplit(writer);
        await logWorkout(writer, daysBefore(1), {'sit_up': 3});
      },
    );
    const line = 'The muscles of 1 exercise are not checked yet: Sit-Up.';
    expect(find.textContaining(line), findsOneWidget);
    tester.widget<BodyPicture>(find.byType(BodyPicture)).onMuscleTap!(
      Muscle.abs,
    );
    await lookAt(tester);
    expect(find.text('Sit-Up'), findsOneWidget);
    expect(find.textContaining(line), findsOneWidget);
  });

  testWidgets('own limits change every picture, and stay after a restart', (
    tester,
  ) async {
    final services = await _open(tester);
    await _openLimits(tester);
    await _type(tester, 0, '5');
    await _type(tester, 1, '13');
    await _tap(tester, find.text('Save'));
    expect(find.byType(LimitsPage), findsNothing);
    expect(find.text('a lot'), findsNWidgets(2));
    await tester.binding.handlePopRoute();
    await lookAt(tester);
    expect(_mark(tester, Muscle.chest), MuscleMark.lot);
    expect(_mark(tester, Muscle.lats), MuscleMark.enough);
    await _tap(tester, find.text('Planned'));
    expect(_mark(tester, Muscle.chest), MuscleMark.lot);

    await startApp(tester, services: services);
    await openMuscles(tester);
    expect(_mark(tester, Muscle.chest), MuscleMark.lot);
  });

  testWidgets('limits that contradict each other are never stored', (
    tester,
  ) async {
    final services = await _open(tester);
    await _openLimits(tester);
    await _type(tester, 0, '21');
    expect(
      find.textContaining('“enough” would start at 21, but “a lot” already'),
      findsOneWidget,
    );
    expect(_canSave(tester), isFalse);
    // Both numbers may be the same.
    await _type(tester, 1, '21');
    expect(_canSave(tester), isTrue);
    for (final none in ['0', '']) {
      await _type(tester, 1, none);
      expect(find.text('Enter both numbers, 1 or higher.'), findsOneWidget);
      expect(_canSave(tester), isFalse);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LimitsPage), findsNothing);
    expect(
      find.text('Not saved. Your limits are still 10 and 20.'),
      findsOneWidget,
    );
    expect(await _stored(services), SetLimits.standard);
  });

  testWidgets('going back stores too, and "Undo" takes it back', (
    tester,
  ) async {
    final services = await _open(tester);
    final own = SetLimits.of(enoughFrom: 8, enoughUpTo: 16)!;
    await services.database.setMuscleLimits(own);
    await tester.pumpAndSettle();
    await _openLimits(tester);
    await _tap(tester, find.text('Back to 10 and 20'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await _stored(services), SetLimits.standard);
    expect(find.text('Your limits are now 10 and 20'), findsOneWidget);
    await lookAt(tester);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(await _stored(services), own);
  });

  testWidgets('going back without a change says nothing', (tester) async {
    await _open(tester);
    await _openLimits(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LimitsPage), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('three quick taps on a muscle open one page', (tester) async {
    await _open(tester);
    final chest = _chest(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(chest);
      await tester.pump(const Duration(milliseconds: 90));
    }
    await lookAt(tester);
    expect(find.byType(MusclePage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await lookAt(tester);
    expect(find.byType(MusclePage), findsNothing);
  });

  testWidgets('"Maybe too much" is nowhere', (tester) async {
    await _open(
      tester,
      fill: (writer) async {
        await fillSplit(writer);
        await logWorkout(writer, daysBefore(1), {'press': 60});
      },
    );
    expect(_mark(tester, Muscle.chest), MuscleMark.lot);
    expect(find.textContaining('too much'), findsNothing);
    await _openChest(tester);
    expect(find.textContaining('too much'), findsNothing);
  });

  testWidgets('a screen reader opens a muscle and hears its numbers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    tester.semantics.performAction(
      find.semantics.byLabel('Chest, Enough'),
      SemanticsAction.tap,
    );
    await lookAt(tester);
    expect(find.byType(MusclePage), findsOneWidget);
    for (final label in [
      '14\nsets\nenough',
      'Your limits: enough from 10, a lot above 20.',
      'The oldest week first: 22; 8; 0; 11; 14; 7; 14; 14',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    semantics.dispose();
  });

  for (final language in languages) {
    testWidgets('fits 320 wide, normal and largest text, $language', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        setPhone(
          tester,
          size: const Size(320, 568),
          language: language,
          textScale: scale,
        );
        await _open(tester);
        for (final period in [0, 1]) {
          await _tap(tester, find.byType(AppChip).at(period));
          expectNothingCutOff(tester);
          await expectEverythingInReach(tester);
          await tester.ensureVisible(find.byType(BodyPicture));
          await tester.pumpAndSettle();
          tester.widget<BodyPicture>(find.byType(BodyPicture)).onMuscleTap!(
            Muscle.triceps,
          );
          await lookAt(tester);
          expectNothingCutOff(tester);
          await expectEverythingInReach(tester);
          await tester.binding.handlePopRoute();
          await lookAt(tester);
        }
        await openPage(tester, const LimitsPage());
        await _type(tester, 0, '88');
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
      }
    });
  }
}
