// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/domain/plans/plan_library.dart';
import 'package:jolokilo/features/more/more_page.dart';
import 'package:jolokilo/features/plans/list/folder_page.dart';
import 'package:jolokilo/features/plans/new_plan_page.dart';
import 'package:jolokilo/features/plans/plan_menu_page.dart';
import 'package:jolokilo/features/plans/plan_page.dart';
import 'package:jolokilo/features/plans/plans_page.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/looks.dart';
import '../support/services.dart';
import 'sample_plans.dart';

/// Taps through the pages as a user does, with the real pages and database.
void main() {
  late AppServices services;

  Future<void> start(WidgetTester tester, {bool filled = true}) async {
    setPhone(tester);
    services = await openServices(tester, fill: filled ? fillPlans : null);
    await startApp(tester, services: services);
    AppRoute.plans
        .open<void>(tester.element(find.byType(Scaffold).first))
        .ignore();
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> tapIcon(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip(name).last);
    await tester.pumpAndSettle();
  }

  Future<PlanLibrary> library() => PlanStore(services.database).read();
  Future<List<String>> plansIn(String id) async => [
    for (final it in (await library()).plansIn(id)) it.plan.name,
  ];

  Future<void> openMenu(WidgetTester tester, String plan) async {
    await tap(tester, plan);
    expect(find.byType(PlanPage), findsOneWidget);
    await tapIcon(tester, 'More for this plan');
    expect(find.byType(PlanMenuPage), findsOneWidget);
  }

  testWidgets('make a folder; a name is needed; it can be the current one', (
    tester,
  ) async {
    await start(tester, filled: false);
    expect(find.text('You have no plans yet.'), findsOneWidget);
    await tapIcon(tester, 'New plan or folder');
    await tap(tester, 'New folder');
    await tap(tester, 'Make folder');
    expect(find.text('Please type a name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '   ');
    await tap(tester, 'Make folder');
    expect(find.text('Please type a name.'), findsOneWidget);
    expect((await library()).folders, isEmpty);

    await tester.enterText(find.byType(TextField), ' Winter ');
    await tap(tester, 'I’m training this now');
    // Two quick taps make one folder.
    await tester.tap(find.text('Make folder'));
    await tester.tap(find.text('Make folder'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(PlansPage), findsOneWidget);
    expect(find.text('Training now'), findsOneWidget);
    expect((await library()).folders.single.name, 'Winter');
  });

  testWidgets('rename a folder and change its place', (tester) async {
    await start(tester);
    await tap(tester, 'Holiday');
    await tapIcon(tester, 'More for this folder');
    expect(find.text('2 of 2'), findsOneWidget);
    await tap(tester, 'Up');
    expect(find.text('1 of 2'), findsOneWidget);
    await tap(tester, 'Rename');
    await tester.enterText(find.byType(TextField), 'By the sea');
    await tap(tester, 'Save');
    expect(find.text('By the sea'), findsOneWidget);
    expect(
      [for (final it in (await library()).others) it.name],
      ['By the sea', 'Home, no machines'],
    );
  });

  testWidgets('the name of the current folder opens it', (tester) async {
    await start(tester);
    await tap(tester, 'Push Pull Legs');
    expect(find.byType(FolderPage), findsOneWidget);
    expect(find.text('I’m training this now'), findsNothing);
    await tapIcon(tester, 'More for this folder');
    expect(find.text('Place in the list'), findsNothing);
  });

  testWidgets('"I’m training this now" and back', (tester) async {
    await start(tester);
    await tap(tester, 'Home, no machines');
    await tap(tester, 'I’m training this now');
    expect(find.byType(PlansPage), findsOneWidget);
    expect((await library()).current!.id, 'home');
    await tap(tester, 'Undo');
    expect((await library()).current!.id, 'ppl');
  });

  testWidgets('a folder in the bin takes its plans along, and back', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, 'Holiday');
    await tapIcon(tester, 'More for this folder');
    expect(
      find.text(
        'Its plan goes with it. You can undo this right after. '
        'Everything stays stored, but the bin can only be opened in a later '
        'version. '
        'Its old plans stay in the archive. Your past workouts stay.',
      ),
      findsOneWidget,
    );
    await tap(tester, 'Move to the bin');
    expect(find.byType(PlansPage), findsOneWidget);
    expect(find.text('“Holiday” is in the bin'), findsOneWidget);
    expect((await library()).folder('holiday'), isNull);
    expect((await library()).plan('hotel'), isNull);
    expect((await library()).archive, hasLength(14));
    await tap(tester, 'Undo');
    expect(await plansIn('holiday'), ['Hotel room']);
  });

  testWidgets('hold a plan to move it, and back', (tester) async {
    await start(tester);
    await tester.longPress(find.text('Pull'));
    await tester.pumpAndSettle();
    await tap(tester, 'Holiday');
    expect(find.text('“Pull” is now in “Holiday”'), findsOneWidget);
    expect(await plansIn('holiday'), ['Hotel room', 'Pull']);
    await tap(tester, 'Undo');
    expect(await plansIn('ppl'), ['Push', 'Pull', 'Legs']);
  });

  testWidgets('move from the menu, into a new folder', (tester) async {
    await start(tester);
    await openMenu(tester, 'Legs');
    await tap(tester, 'Move to another folder');
    await tap(tester, 'New folder');
    await tester.enterText(find.byType(TextField), 'Winter');
    await tap(tester, 'Make folder');
    expect(find.text('“Legs” is now in “Winter”'), findsOneWidget);
    expect(find.byType(PlanPage), findsOneWidget);
    final winter = (await library()).folders.last;
    expect(await plansIn(winter.id), ['Legs']);
    expect(await plansIn('ppl'), ['Push', 'Pull']);
  });

  testWidgets('rename a plan', (tester) async {
    await start(tester);
    await openMenu(tester, 'Push');
    await tap(tester, 'Rename');
    expect(find.text('Rename plan'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Chest day');
    await tap(tester, 'Save');
    expect(find.text('Chest day'), findsOneWidget);
    expect((await plansIn('ppl')).first, 'Chest day');
  });

  for (final (row, notice, left) in [
    ('Archive', '“Push” is in the archive', ['Pull', 'Legs']),
    ('Move to the bin', '“Push” is in the bin', ['Pull', 'Legs']),
    (
      'Copy',
      '“Push (copy)” is in the list',
      ['Push', 'Push (copy)', 'Pull', 'Legs'],
    ),
  ]) {
    testWidgets('$row, from the menu of a plan, and back', (tester) async {
      await start(tester);
      await openMenu(tester, 'Push');
      await tap(tester, row);
      expect(find.byType(PlansPage), findsOneWidget);
      expect(find.byType(PlanPage), findsNothing);
      expect(find.text(notice), findsOneWidget);
      expect(await plansIn('ppl'), left);
      await tap(tester, 'Undo');
      expect(await plansIn('ppl'), ['Push', 'Pull', 'Legs']);
    });
  }

  testWidgets('a plan from 2019 comes back from the archive', (tester) async {
    await start(tester);
    expect(find.text('14 old plans, the oldest from 2019'), findsOneWidget);
    await tap(tester, 'Archive');
    expect(find.text('last done 8 Nov 2019'), findsOneWidget);
    await tap(tester, 'Bring back');
    expect(find.text('“My first plan” is back in “Holiday”'), findsOneWidget);
    expect(find.text('13 old plans'), findsOneWidget);
    expect(await plansIn('holiday'), ['Hotel room', 'My first plan']);
    await tap(tester, 'Undo');
    expect(find.text('14 old plans'), findsOneWidget);
  });

  testWidgets('"Add a plan" gives the folder to the next page', (tester) async {
    await start(tester);
    await tap(tester, 'Home, no machines');
    await tap(tester, 'Add a plan');
    final page = tester.element(find.byType(NewPlanPage));
    expect(AppRoute.argumentOf<String?>(page), 'home');
  });

  testWidgets('"New plan" in the list gives no folder', (tester) async {
    await start(tester);
    await tapIcon(tester, 'New plan or folder');
    await tap(tester, 'New plan');
    final page = tester.element(find.byType(NewPlanPage));
    expect(AppRoute.argumentOf<String?>(page), isNull);
  });

  testWidgets('the tabs below the plans lead to the tabs', (tester) async {
    await start(tester);
    await tester.tap(
      find
          .descendant(
            of: find.byType(AppTabBar),
            matching: find.byType(InkWell),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(find.byType(PlansPage), findsNothing);
    expect(find.byType(MorePage).hitTestable(), findsOneWidget);
  });

  testWidgets('what can’t be stored is said, and nothing is lost', (
    tester,
  ) async {
    await start(tester);
    await openMenu(tester, 'Push');
    await tester.runAsync(
      () => services.database.write(
        (writer) => writer.run(
          'CREATE TRIGGER full BEFORE UPDATE ON plan '
          "BEGIN SELECT RAISE(ABORT, 'full'); END",
        ),
      ),
    );
    await tap(tester, 'Move to the bin');
    expect(
      find.text('That didn’t work, and nothing was changed. Please try again.'),
      findsOneWidget,
    );
    expect(find.byType(PlanMenuPage), findsOneWidget);
    expect(await plansIn('ppl'), ['Push', 'Pull', 'Legs']);
  });

  testWidgets('plans that can’t be read are not called missing', (
    tester,
  ) async {
    setPhone(tester);
    await startApp(tester);
    await openPage(tester, const PlansPage());
    expect(find.textContaining('They are still there.'), findsOneWidget);
    expect(find.text('You have no plans yet.'), findsNothing);
  });

  testWidgets('a folder with only archived plans says so', (tester) async {
    await start(tester);
    final store = PlanStore(services.database);
    for (final it in (await store.read()).plansIn('ppl')) {
      await store.archivePlan(it.plan.id);
    }
    await tester.pumpAndSettle();
    expect(find.text('All its plans are in the archive.'), findsWidgets);
    expect(find.text('No plans in it yet'), findsNothing);
  });
}
