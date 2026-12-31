// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/features/muscles/plan_muscles_page.dart';
import 'package:jolokilo/features/plans/list/archive_page.dart';
import 'package:jolokilo/features/plans/plan_menu_page.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:jolokilo/widgets/time_chart.dart';
import 'package:jolokilo/widgets/time_scale.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'plan_muscles_samples.dart';
import 'sample_split.dart';
import 'sample_training.dart';

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await lookAt(tester);
}

Future<void> _tapChip(WidgetTester tester, String text) async {
  await tester.tap(find.widgetWithText(AppChip, text));
  await lookAt(tester);
}

TimeChart _chart(WidgetTester tester) => tester.widget(find.byType(TimeChart));

void main() {
  testWidgets('from the menu of the plan to its muscles', (tester) async {
    setPhone(tester);
    await startApp(
      tester,
      services: await openServices(
        tester,
        fill: fillPlanHistory,
        now: () => tuesday,
      ),
    );
    await openPage(tester, const PlanMenuPage(), argument: 'push');
    await _tap(tester, 'Muscles over time');
    expect(find.byType(PlanMusclesPage), findsOneWidget);
    await _tapChip(tester, 'Chest');
    expect(find.text('Chest: sets per workout'), findsOneWidget);
    final months = _chart(tester).dots;
    expect(months.last.value, 7);

    await _tapChip(tester, 'All');
    final all = _chart(tester).dots;
    expect(all.length, greaterThan(months.length));
    // One dot for each workout and none between, at its real place in time.
    expect(all.map((it) => it.day).toSet(), hasLength(all.length));
    final scale = DayScale(all.first.day, tuesday.day);
    final a = scale.of(all[1].day) - scale.of(all[0].day);
    expect(a * scale.days, closeTo(14, 0.001));

    await _tapChip(tester, 'Triceps');
    expect(find.text('Triceps: sets per workout'), findsOneWidget);
    expect(_chart(tester).inWords, contains('Triceps'));
  });

  testWidgets('years of workouts: a ring for each month', (tester) async {
    setPhone(tester);
    await startApp(
      tester,
      services: await openServices(
        tester,
        fill: fillYearsOfPlan,
        now: () => tuesday,
      ),
    );
    await openPage(tester, const PlanMusclesPage('push'));
    await _tapChip(tester, 'Chest');
    expect(find.text('Chest: sets per workout'), findsOneWidget);
    expect(_chart(tester).areAverages, isFalse);
    expect(_chart(tester).fromZero, isTrue);
    expect(find.textContaining('Each dot is a workout'), findsOneWidget);

    await _tapChip(tester, 'All');
    expect(find.text('Chest: average sets per workout'), findsOneWidget);
    expect(find.textContaining('each ring stands for a month'), findsOneWidget);
    expect(find.textContaining('Each dot is a workout'), findsNothing);
    expect(find.textContaining('one whole month without'), findsOneWidget);
    final chart = _chart(tester);
    expect(chart.areAverages, isTrue);
    expect(chart.fromZero, isTrue);
    expect(chart.dots.length, inInclusiveRange(50, 61));
    expect(chart.gaps, hasLength(1));
  });

  testWidgets('from the archive', (tester) async {
    setPhone(tester);
    await startApp(
      tester,
      services: await openServices(
        tester,
        now: () => tuesday,
        fill: (writer) async {
          await fillSplit(writer, plans: trainedPlans);
          await addPlan(
            writer,
            'old',
            'Old push',
            {'bench_press': 3}, //
            archived: daysBefore(700).utc,
          );
          await logWorkout(
            writer,
            daysBefore(800),
            {'bench_press': 3},
            plan: 'old', //
          );
        },
      ),
    );
    await openPage(tester, const ArchivePage());
    await _tap(tester, 'Old push');
    expect(find.byType(PlanMusclesPage), findsOneWidget);
    expect(_chart(tester).dots.single.value, 3);
    expect(find.text('3 sets'), findsOneWidget);
  });
}
