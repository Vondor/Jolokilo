// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/features/exercises/exercise_page.dart';
import 'package:jolokilo/features/progress/exercise_progress_page.dart';
import 'package:jolokilo/widgets/app_switch.dart';
import 'package:jolokilo/widgets/time_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../body/samples.dart' show openTab;
import 'samples.dart';

TimeChart _chart(WidgetTester tester) =>
    tester.widget<TimeChart>(find.byType(TimeChart));

void main() {
  testWidgets('from the list to one exercise, trend line off and on', (
    tester,
  ) async {
    setPhone(tester);
    await startApp(tester, services: await openProgress(tester));
    await openTab(tester, 2);
    expect(find.text('getting stronger'), findsNWidgets(2));
    expect(find.text('getting weaker'), findsOneWidget);
    expect(find.text('no clear change for 3 months'), findsOneWidget);
    await lookAt(tester);
    await tester.tap(find.text('Squat'));
    await lookAt(tester);
    expect(find.byType(ExerciseProgressPage), findsOneWidget);
    expect(_chart(tester).dots, hasLength(15));
    final trend = _chart(tester).trend!;
    expect((trend.start.day, trend.end.day), ('2026-10-02', '2026-12-29'));
    expect(find.textContaining('is the trend'), findsOneWidget);
    await tester.tap(find.byType(SwitchPicture));
    await lookAt(tester);
    expect(_chart(tester).trend, isNull);
    expect(find.textContaining('is the trend'), findsNothing);
    // What the rules say stays.
    expect(find.text('You’re getting stronger here'), findsOneWidget);
  });

  testWidgets('a new workout changes the open page', (tester) async {
    setPhone(tester);
    final services = await openProgress(tester);
    await startApp(tester, services: services);
    await openPage(tester, const ExerciseProgressPage(), argument: 'leg_curl');
    expect(_chart(tester).dots, hasLength(2));
    await services.database.write(
      (writer) => train(writer, 'leg_curl', const [(0, 45, 10)], prefix: 'new'),
    );
    await tester.pumpAndSettle();
    expect(_chart(tester).dots, hasLength(3));
    expect(find.text('45 kg × 10'.replaceAll(' ', '\u00a0')), findsOneWidget);
  });

  testWidgets('a screen reader gets the chart in words', (tester) async {
    setPhone(tester);
    await startApp(tester, services: await openProgress(tester));
    await openPage(tester, const ExerciseProgressPage(), argument: 'squat');
    expect(
      find.bySemanticsLabel(
        'Chart. Estimated max in kg: 15 workouts, 2 Oct to 29 Dec. '
        'First 107.7 kg, last 126.7 kg, lowest 107.7 kg, highest 126.7 kg. '
        'Longest gap between two workouts: 9 days.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('two workouts on one day are two dots', (tester) async {
    setPhone(tester);
    await startApp(
      tester,
      services: await openProgress(
        tester,
        fill: (writer) async {
          await train(writer, 'squat', const [(0, 80, 8)]);
          await train(writer, 'squat', const [(0, 90, 8)], prefix: 'b');
        },
      ),
    );
    await openPage(tester, const ExerciseProgressPage(), argument: 'squat');
    expect(_chart(tester).dots.map((it) => it.day), [
      '2026-12-29',
      '2026-12-29',
    ]);
    expect(tester.takeException(), isNull);
    expect(
      find.bySemanticsLabel(RegExp('2 workouts, 29 Dec. First')),
      findsOneWidget,
    );
  });

  testWidgets('says that a long set has no place in the chart', (tester) async {
    setPhone(tester);
    await startApp(
      tester,
      services: await openProgress(
        tester,
        fill: (writer) =>
            train(writer, 'squat', const [(9, 80, 8), (6, 60, 15), (3, 80, 8)]),
      ),
    );
    await openPage(tester, const ExerciseProgressPage(), argument: 'squat');
    expect(_chart(tester).dots, hasLength(2));
    expect(
      find.textContaining('1 workout is not in the chart'),
      findsOneWidget,
    );
  });

  testWidgets('"First in the chart" is a workout that is in it', (
    tester,
  ) async {
    setPhone(tester);
    await startApp(
      tester,
      services: await openProgress(
        tester,
        fill: (writer) => train(writer, 'squat', const [
          (28, 60, 15), (9, 80, 8), (6, 82.5, 8), (3, 85, 8), //
        ]),
      ),
    );
    await openPage(tester, const ExerciseProgressPage(), argument: 'squat');
    final first = find.textContaining('First in the chart');
    expect(_chart(tester).dots.first.day, '2026-12-20');
    expect(tester.widget<Text>(first).data, contains('20 Dec: 80'));
  });

  testWidgets('a year of rising results is never told to wait', (tester) async {
    setPhone(tester);
    for (var since = 0; since < 10; since++) {
      final services = await openProgress(
        tester,
        fill: (writer) => train(writer, 'squat', [
          for (var i = 0; i <= 36; i++)
            (
              360 - 10 * i + since,
              60 + i ~/ 5 * 2.5,
              const [8, 7, 8, 6][i % 4],
            ),
        ]),
      );
      await startApp(tester, services: services);
      await openPage(tester, const ExerciseProgressPage(), argument: 'squat');
      for (final span in ['3 months', '1 year']) {
        await tester.tap(find.text(span));
        await tester.pumpAndSettle();
        expect(find.textContaining('it can say more'), findsNothing);
        expect(find.text('No trend yet'), findsNothing);
      }
    }
  });

  testWidgets('after a break it says since when it counts, and why', (
    tester,
  ) async {
    setPhone(tester);
    await startApp(
      tester,
      services: await openProgress(
        tester,
        fill: (writer) => train(writer, 'squat', [
          for (var i = 0; i < 40; i++) (380 - 7 * i, 60 + i / 2, 8),
          for (var i = 0; i < 9; i++) (56 - 7 * i, 70, 8 - i % 2),
        ]),
      ),
    );
    await openPage(tester, const ExerciseProgressPage(), argument: 'squat');
    expect(find.text('No trend yet'), findsOneWidget);
    expect(find.textContaining('has counted since 3 Nov'), findsOneWidget);
    expect(find.textContaining('After 3 weeks without'), findsOneWidget);
  });

  testWidgets('the page of an exercise leads to its chart', (tester) async {
    setPhone(tester);
    await startApp(tester, services: await openProgress(tester));
    await openPage(tester, const ExercisePage(), argument: 'squat');
    await tester.ensureVisible(find.text('My results so far'));
    await lookAt(tester);
    await tester.tap(find.text('My results so far'));
    await lookAt(tester);
    expect(find.byType(TimeChart), findsOneWidget);
  });

  testWidgets('an exercise that is gone says so', (tester) async {
    setPhone(tester);
    await startApp(tester, services: await openProgress(tester));
    await openPage(tester, const ExerciseProgressPage(), argument: 'erased');
    expect(find.byType(TimeChart), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320 px wide with the largest text', (tester) async {
    for (final language in languages) {
      setPhone(
        tester,
        size: const Size(320, 640),
        language: language,
        textScale: 2,
      );
      final services = await openProgress(
        tester,
        fill: (writer) async {
          await fillAll(writer);
          await train(writer, 'farmers_walk', const [
            (400, 0, 45),
            (2, 0, 30),
          ], kind: ExerciseKind.seconds);
        },
      );
      await startApp(tester, services: services);
      await openTab(tester, 2);
      expectNothingCutOff(tester);
      for (final id in ['squat', 'dips', 'own', 'plank', 'farmers_walk']) {
        await startApp(tester, services: services);
        await openPage(tester, const ExerciseProgressPage(), argument: id);
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
      }
    }
  });
}
