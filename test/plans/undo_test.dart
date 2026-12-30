// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/plan_library.dart';
import 'package:jolokilo/features/plans/change_plan_page.dart';
import 'package:jolokilo/features/plans/plan_exercise_page.dart';
import 'package:jolokilo/features/plans/plans_page.dart';
import 'package:jolokilo/widgets/app_messages.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/looks.dart';
import '../support/services.dart';
import '../support/slow_database.dart';
import 'sample_plans.dart';

/// "Undo" is there also when the row or the page that did something is gone
/// before the phone has stored it.
void main() {
  late AppServices services;
  late SlowFactory slow;

  /// Time for a few pages and steps, while things also move.
  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  Future<void> start(WidgetTester tester) async {
    setPhone(tester);
    slow = SlowFactory(databaseFactoryFfiNoIsolate);
    services = await openServices(tester, fill: fillPlans, factory: slow);
    await startApp(tester, services: services);
    AppRoute.plans
        .open<void>(tester.element(find.byType(Scaffold).first))
        .ignore();
    await tester.pumpAndSettle();
    slow.pause = const Duration(milliseconds: 10);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await wait(tester);
  }

  Future<void> tapIcon(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip(name).last);
    await wait(tester);
  }

  /// Until the slow steps are over, also those that read the pages again.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    slow.pause = const Duration(milliseconds: 10);
    await wait(tester);
  }

  /// Taps, and goes back before anything is stored.
  Future<void> tapAndLeave(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    slow.pause = const Duration(milliseconds: 200);
    await tester.tap(find.text(text).last);
    await tester.pump();
    await tester.tap(find.byTooltip('Back').last);
    await settle(tester);
  }

  Future<PlanLibrary> library() async {
    slow.pause = Duration.zero;
    return PlanStore(services.database).read();
  }

  Future<List<String>> plansIn(String id) async => [
    for (final it in (await library()).plansIn(id)) it.plan.name,
  ];

  testWidgets('a held plan goes into a new folder that is the current one', (
    tester,
  ) async {
    await start(tester);
    await tester.longPress(find.text('Pull'));
    await wait(tester);
    await tap(tester, 'New folder');
    await tester.enterText(find.byType(TextField), 'Winter');
    await tap(tester, 'I’m training this now');
    await tap(tester, 'Make folder');
    expect(find.text('“Pull” is now in “Winter”'), findsOneWidget);
    expect(await plansIn('ppl'), ['Push', 'Legs']);
    await tap(tester, 'Undo');
    expect(await plansIn('ppl'), ['Push', 'Pull', 'Legs']);
  });

  for (final (row, notice) in [
    ('Archive', '“Push” is in the archive'),
    ('Move to the bin', '“Push” is in the bin'),
    ('Copy', '“Push (copy)” is in the list'),
  ]) {
    testWidgets('$row in the menu of a plan, then back', (tester) async {
      await start(tester);
      await tap(tester, 'Push');
      await tapIcon(tester, 'More for this plan');
      await tapAndLeave(tester, row);
      expect(find.text(notice), findsOneWidget);
      await tap(tester, 'Undo');
      expect(await plansIn('ppl'), ['Push', 'Pull', 'Legs']);
    });
  }

  testWidgets('a folder into the bin, then back', (tester) async {
    await start(tester);
    await tap(tester, 'Holiday');
    await tapIcon(tester, 'More for this folder');
    await tapAndLeave(tester, 'Move to the bin');
    expect(find.text('“Holiday” is in the bin'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(await plansIn('holiday'), ['Hotel room']);
  });

  testWidgets('another current folder, then back: only one page closes', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, 'Holiday');
    await tapAndLeave(tester, 'I’m training this now');
    expect(find.byType(PlansPage), findsOneWidget);
    await tap(tester, 'Undo');
    expect((await library()).current!.id, 'ppl');
  });

  testWidgets('"I’m training this now" tapped twice: "Undo" still works', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, 'Holiday');
    slow.pause = const Duration(milliseconds: 200);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('I’m training this now'));
      await tester.pump(const Duration(milliseconds: 150));
    }
    await settle(tester);
    await tap(tester, 'Undo');
    expect((await library()).current!.id, 'ppl');
  });

  testWidgets('a plan out of the archive, then back', (tester) async {
    await start(tester);
    await tap(tester, 'Archive');
    await tapAndLeave(tester, 'Bring back');
    expect(find.text('“My first plan” is back in “Holiday”'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(await plansIn('holiday'), ['Hotel room']);
  });

  testWidgets('starter plans, then back: only one page closes', (tester) async {
    await start(tester);
    await tapIcon(tester, 'New plan or folder');
    await tap(tester, 'New plan');
    await tapAndLeave(tester, 'Full body');
    expect(find.byType(PlansPage), findsOneWidget);
    expect(find.text('You’re now training “Full body”'), findsOneWidget);
    expect((await library()).current!.name, 'Full body');
    await tap(tester, 'Undo');
    expect((await library()).current!.id, 'ppl');
  });

  Future<List<PlanExercise>> push() async {
    slow.pause = Duration.zero;
    return services.database.read.all(
      PlanExercises.table,
      where: [PlanExercises.planId('push')],
      orderBy: 'position',
    );
  }

  Future<void> openFirst(WidgetTester tester) async {
    await start(tester);
    await tap(tester, 'Push');
    await tap(tester, 'Change plan');
    await tester.tap(find.byType(AppRow).hitTestable().first);
    await wait(tester);
    expect(find.byType(PlanExercisePage), findsOneWidget);
  }

  testWidgets('an exercise out of a plan, then back', (tester) async {
    await openFirst(tester);
    slow.pause = const Duration(milliseconds: 200);
    await tester.tap(find.byTooltip('Remove from plan'));
    await tester.pump();
    await tester.tap(find.byTooltip('Back').last);
    await settle(tester);
    expect(find.byType(ChangePlanPage), findsOneWidget);
    expect(await push(), hasLength(4));
    await tap(tester, 'Undo');
    expect(await push(), hasLength(5));
  });

  testWidgets('other numbers, then back twice', (tester) async {
    await openFirst(tester);
    await tester.tap(find.bySemanticsLabel('Sets: more'));
    await wait(tester);
    slow.pause = const Duration(milliseconds: 200);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Back').last);
      await tester.pump();
    }
    await settle(tester);
    expect(find.byType(ChangePlanPage), findsOneWidget);
    expect((await push()).first.sets, 5);
    await tap(tester, 'Undo');
    expect((await push()).first.sets, 4);
  });

  testWidgets('other numbers, then the same exercise again: no old "Undo"', (
    tester,
  ) async {
    await openFirst(tester);
    await tester.tap(find.bySemanticsLabel('Sets: more'));
    await wait(tester);
    await tester.tap(find.byTooltip('Back').last);
    await settle(tester);
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.byType(AppRow).hitTestable().first);
    await wait(tester);
    expect(find.byType(PlanExercisePage), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('a message that still waits for the one before it goes, too', (
    tester,
  ) async {
    await start(tester);
    final app = tester.element(find.byType(PlansPage));
    var undone = 0;
    for (final text in ['One', 'Two']) {
      showNotice(app, text, onUndo: () => undone++);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tap(tester, 'Push');
    expect(find.text('Undo'), findsNothing);
    // The next message comes as always, and one without "Undo" stays.
    if (app.mounted) showNotice(app, 'Three');
    await wait(tester);
    await tapIcon(tester, 'More for this plan');
    expect(find.text('Three'), findsWidgets);
    expect(undone, 0);
  });
}
