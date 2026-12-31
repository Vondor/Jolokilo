// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/muscles/limits_store.dart';
import 'package:jolokilo/data/progress/careful_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/day.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';
import 'package:jolokilo/domain/progress/careful.dart';
import 'package:jolokilo/features/muscles/lighter_week_page.dart';
import 'package:jolokilo/features/muscles/too_much_box.dart';
import 'package:jolokilo/pictures/body_picture.dart';
import 'package:jolokilo/pictures/muscle.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';

import '../../support/looks.dart';
import '../progress/samples.dart';
import '../progress/try_samples.dart';
import 'too_much_samples.dart';

const _title = 'Your chest may need a break';

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).hitTestable().last);
  await lookAt(tester);
}

MuscleMark? _chest(WidgetTester tester) =>
    tester.widget<BodyPicture>(find.byType(BodyPicture)).marks[Muscle.chest];

Future<List<(String?, String?)>> _answers(AppServices services) async => [
  for (final it in await services.database.read.all(ProgressAnswers.table))
    (it.answer, it.askAgainDay),
];

Future<AppServices> _open(WidgetTester tester) async {
  setPhone(tester);
  final services = await withTooMuch(tester);
  await startApp(tester, services: services);
  await openTrained(tester);
  return services;
}

void main() {
  testWidgets('the hint says why, and "I am fine with this" ends it', (
    tester,
  ) async {
    final services = await _open(tester);
    expect(find.text(_title), findsOneWidget);
    expect(find.textContaining('24 sets in the last 7 days'), findsOneWidget);
    expect(find.textContaining('“Bench press”'), findsOneWidget);
    expect(find.textContaining('everybody is different'), findsOneWidget);
    expect(_chest(tester), MuscleMark.maybeTooMuch);

    await _tap(tester, 'I’m fine with this');
    expect(find.text(_title), findsNothing);
    expect(_chest(tester), MuscleMark.lot);
    expect(await _answers(services), [('fine', dayAfter(today.day, 91))]);
    await _tap(tester, 'Undo');
    expect(find.text(_title), findsOneWidget);
    expect(await _answers(services), isEmpty);
  });

  testWidgets('a lighter week changes no plan, can be ended and undone', (
    tester,
  ) async {
    final services = await _open(tester);
    Future<List<int>> sets() async => [
      for (final it in await services.database.read.all(PlanExercises.table))
        it.sets,
    ];
    final before = await sets();
    await _tap(tester, 'Try a lighter week');
    expect(find.text('2 instead of 4 sets'), findsOneWidget);
    expect(find.text('2 instead of 3 sets'), findsOneWidget);
    // Looking is not a yes.
    expect(await _answers(services), isEmpty);
    await _tap(tester, 'Start today');
    expect(find.byType(LighterWeekPage), findsNothing);
    expect(find.text(_title), findsNothing);
    expect(find.text('Lighter week: Chest'), findsOneWidget);
    expect(_chest(tester), MuscleMark.lot);
    expect(await _answers(services), [
      ('lighter_week', dayAfter(today.day, 42)),
    ]);
    expect(await sets(), before);

    await _tap(tester, 'What to do');
    await _tap(tester, 'End it now');
    expect(find.text('Lighter week: Chest'), findsNothing);
    expect(find.text(_title), findsNothing);
    expect((await _answers(services)).single.$1, 'lighter_week_ended');
    await _tap(tester, 'Undo');
    expect(find.text('Lighter week: Chest'), findsOneWidget);
  });

  testWidgets('higher limits of the user take the hint away', (tester) async {
    final services = await _open(tester);
    await services.database.setMuscleLimits(
      SetLimits.of(enoughFrom: 10, enoughUpTo: 24)!,
    );
    await lookAt(tester);
    expect(find.text(_title), findsNothing);
    expect(_chest(tester), MuscleMark.enough);
  });

  for (final language in languages) {
    testWidgets('both buttons are in sight without scrolling, $language', (
      tester,
    ) async {
      setPhone(tester, language: language);
      await startApp(tester, services: await withTooMuch(tester));
      await openTrained(tester);
      final buttons = find.descendant(
        of: find.byType(TooMuchBox),
        matching: find.byType(AppButton),
      );
      expect(buttons, findsNWidgets(2));
      final bar = tester.getRect(find.byType(AppTabBar)).top;
      expect(tester.getRect(buttons.last).bottom, lessThanOrEqualTo(bar));
    });
  }

  testWidgets('silent during a test, and back once it is over', (tester) async {
    setPhone(tester);
    for (final (daysAgo, count) in [(55, 0), (56, 1)]) {
      final services = await openProgress(
        tester,
        fill: (writer) async {
          await fillTooMuch(writer);
          // It is about the other exercise for the chest.
          await addTest(
            writer,
            daysAgo: daysAgo,
            exercise: 'incline_press',
            place: 'Push incline_press again',
          );
        },
      );
      await startApp(tester, services: services);
      await openTrained(tester);
      expect(
        find.text(_title),
        findsNWidgets(count),
        reason: 'test began $daysAgo days ago',
      );
      expect(
        _chest(tester),
        count == 0 ? MuscleMark.lot : MuscleMark.maybeTooMuch,
      );
    }
  });

  testWidgets('silent where something hurts', (tester) async {
    final services = await _open(tester);
    await CarefulStore(
      services.database,
      now: services.now,
    ).careFor(BodyRegion.shoulder);
    await lookAt(tester);
    expect(find.text(_title), findsNothing);
    expect(_chest(tester), MuscleMark.lot);
  });
}
