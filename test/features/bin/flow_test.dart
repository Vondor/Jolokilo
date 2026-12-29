// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/features/bin/bin_page.dart';
import 'package:jolokilo/features/exercises/exercise_page.dart';
import 'package:jolokilo/features/exercises/own_exercise_page.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../exercises/samples.dart' show addOwn, ownId;
import 'samples.dart';

void main() {
  late AppServices services;
  late Clock clock;

  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await lookAt(tester);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Finder bringBack(String title) => find.descendant(
    of: find.ancestor(of: text(title), matching: find.byType(AppRow)),
    matching: find.text('Bring back'),
  );

  List<String> lines(WidgetTester tester) => [
    for (final it in tester.widgetList<AppRow>(
      find.descendant(
        of: find.byType(Scaffold).last,
        matching: find.byType(AppRow),
      ),
    ))
      '${it.title} | ${it.sub}'.replaceAll('\u00a0', ' '),
  ];

  Future<void> open(WidgetTester tester) async {
    // Everything at once, without scrolling.
    setPhone(tester, size: const Size(390, 1200));
    (services, clock) = await openBin(tester);
    await startApp(tester, services: services);
    await tap(tester, find.text('More').last);
    expect(text('11 things'), findsOneWidget);
    await tap(tester, find.text('Bin'));
  }

  testWidgets('every kind says what it is and how long it stays', (
    tester,
  ) async {
    await open(tester);
    expect(lines(tester), [
      'Running, 25 Dec 2026 | gone in 28 days',
      '3 sets, 27 Dec 2026 | Pull, gone in 27 days',
      'Squat, 100 kg × 8 | Set from 26 Dec 2026, gone in 23 days',
      'Folder “Winter” | with 2 plans, gone in 20 days',
      'Plan “Arms” | gone in 18 days',
      'Workout, 24 Dec 2026 | Push, gone in 14 days',
      'Exercise “Garage press” | gone in 8 days',
    ]);
    expect(find.text('Bring back'), findsNWidgets(6));
  });

  testWidgets('bringing back, and back into the bin with "Undo"', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, bringBack('Folder “Winter”'));
    expect(text('Back again: Folder “Winter”'), findsOneWidget);
    expect(lines(tester), hasLength(6));
    await tap(tester, find.text('Undo'));
    expect(lines(tester), hasLength(7));

    // Its folder is still in the bin.
    await tap(tester, bringBack('Plan “Arms”'));
    expect(
      text('Back again: Plan “Arms”. It is in no folder now.'),
      findsOneWidget,
    );
    await tap(tester, bringBack('Workout, 24 Dec 2026'));
    expect([
      for (final it in await services.workouts.past()) it.workout.planId,
    ], contains('push'));
    expect(lines(tester), hasLength(5));
  });

  testWidgets('a double tap brings one thing back, not the next one too', (
    tester,
  ) async {
    await open(tester);
    await lookAt(tester);
    final place = tester.getCenter(bringBack('Running, 25 Dec 2026'));
    await tester.tapAt(place);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(place);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(place);
    await tester.pumpAndSettle();
    expect(lines(tester), hasLength(6));
    expect(find.byType(BinPage), findsOneWidget);
  });

  testWidgets('removed sets of one workout: each by itself, and the page '
      'closes with the last one', (tester) async {
    await open(tester);
    await tap(tester, text('3 sets, 27 Dec 2026'));
    expect(text('Pull, 27 Dec 2026'), findsOneWidget);
    expect(
      [for (final it in lines(tester)) it.split(' | ').first],
      unorderedEquals([
        'Lat pulldown, 60 kg × 10',
        'Lat pulldown, 60 kg × 10',
        'Biceps curl, 14 kg × 12',
      ]),
    );
    expect(lines(tester), hasLength(3));
    await tap(tester, find.text('Bring back').last);
    expect(lines(tester), hasLength(2));
    await tap(tester, find.text('Undo'));
    expect(lines(tester), hasLength(3));
    for (var left = 3; left > 0; left--) {
      await tap(tester, find.text('Bring back').last);
    }
    expect(find.text('Removed sets'), findsNothing);
    expect(find.byType(BinPage), findsOneWidget);
    expect(lines(tester), hasLength(6));
  });

  testWidgets('emptying asks first, and an "Undo" that is still there does '
      'not bring half of it back', (tester) async {
    await open(tester);
    final past = await services.workouts.past();
    await tap(tester, bringBack('Running, 25 Dec 2026'));
    await tap(tester, find.text('Undo'));
    await tap(tester, bringBack('Running, 25 Dec 2026'));
    await tap(tester, find.text('Empty the bin now'));
    expect(
      text(
        '10 things are erased for good, with everything that belongs to them. '
        'You can’t undo this. Everything outside the bin stays.',
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Cancel'));
    expect(lines(tester), hasLength(6));

    await tap(tester, find.text('Empty the bin now'));
    await tap(tester, find.text('Erase for good'));
    expect(find.textContaining('The bin is empty.'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(find.text('Empty the bin now'), findsNothing);
    expect(await services.workouts.past(), hasLength(past.length));
    expect(await services.database.read.all(CardioEntries.table), hasLength(1));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Empty'), findsOneWidget);
  });

  testWidgets('an own exercise that a plan has stays, and says so', (
    tester,
  ) async {
    setPhone(tester);
    (services, clock) = await openSplit(tester);
    await services.database.write((writer) async {
      await addOwn(writer);
      await writer.run(
        'UPDATE plan_exercise SET exercise_id = ? WHERE id = ?',
        [ownId, 'push side_raise'],
      );
    });
    await startApp(tester, services: services);
    await openPage(tester, const ExercisePage(), argument: ownId);
    await tap(tester, find.text('Change exercise'));
    await tap(tester, find.text('Move to the bin'));
    // There is nothing to explain any more.
    expect(find.byType(OwnExercisePage), findsNothing);
    expect(find.byType(ExercisePage), findsNothing);
    expect(text('“Garage press” is in the bin'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(
      (await services.database.read.one(Exercises.table, ownId))!.deletion,
      isNull,
    );

    await services.database.binOwnExercise(ownId, now: clock.now.utc);
    await openPage(tester, const BinPage());
    expect(lines(tester), [
      'Exercise “Garage press” | Stays as long as it is in “Push”',
    ]);
    expect(find.text('Empty the bin now'), findsNothing);
    await PlanStore(services.database, now: clock.call).binPlan('push');
    await tester.pumpAndSettle();
    expect(find.text('Empty the bin now'), findsOneWidget);
  });

  testWidgets('something that is gone meanwhile: the list just follows', (
    tester,
  ) async {
    await open(tester);
    final bin = BinStore(services.database, now: clock.call);
    await bin.empty(await bin.read());
    await tester.pumpAndSettle();
    expect(find.textContaining('The bin is empty.'), findsOneWidget);
  });
}
