// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/features/plans/change_plan_page.dart';
import 'package:jolokilo/features/plans/goal_texts.dart';
import 'package:jolokilo/features/plans/plan_exercise_page.dart';
import 'package:jolokilo/l10n/generated/app_localizations_de.dart';
import 'package:jolokilo/l10n/generated/app_localizations_en.dart';
import 'package:jolokilo/l10n/generated/app_localizations_pl.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'samples.dart';

/// "Different for each set", with the real pages and database. "Push" has the
/// bench press with 4 × 80 kg × 8, "Full body" with 3 × 70 kg × 10.
void main() {
  late AppServices services;

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await lookAt(tester);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text).last);

  Future<void> open(
    WidgetTester tester, {
    String exercise = 'Bench press',
    String plan = 'push',
    bool filled = false,
  }) async {
    setPhone(tester);
    services = await openServices(
      tester,
      fill: (writer) async {
        await fillEditorPlans(writer);
        if (filled) await fillDifferentSets(writer);
      },
    );
    await startApp(tester, services: services);
    AppRoute.changePlan
        .open<void>(tester.element(find.byType(Scaffold).first), argument: plan)
        .ignore();
    await tester.pumpAndSettle();
    await tapText(tester, exercise);
  }

  Finder more(String label) => find.bySemanticsLabel('$label: more');
  Finder less(String label) => find.bySemanticsLabel('$label: less');
  final eachSwitch = find.byType(AppSwitchRow).first;
  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<SetGoals> goals(String id) async =>
      (await services.database.read.withGoals(
        (await services.database.read.one(PlanExercises.table, id))!,
      )).goals;
  final texts = AppLocalizationsEn();
  String plain(String text) => text.replaceAll('\u200b', '');
  Future<String> stored([String id = 'push_bench_press']) async =>
      plain(texts.goals(await goals(id)));

  /// What the rows of the list say.
  List<String> rows(WidgetTester tester) => [
    for (final row in tester.widgetList<AppRow>(find.byType(AppRow)))
      if (row.title.startsWith('Set '))
        '${row.title} ${(row.value! as Text).data}',
  ];

  testWidgets('a pyramid by buttons and by typing', (tester) async {
    await open(tester);
    expect(rows(tester), isEmpty);
    await tap(tester, eachSwitch);
    expect(rows(tester), [
      for (var set = 1; set <= 4; set++) 'Set $set 80 kg × 8',
    ]);
    await tap(tester, less('Set 1: Weight'));
    await tap(tester, more('Set 1: Repetitions'));
    await tapText(tester, 'Set 3');
    // Set 1: two fields, set 3: the second pair, after "Sets".
    await tester.ensureVisible(find.byType(TextField).at(3));
    await tester.enterText(find.byType(TextField).at(3), '92,5');
    await tester.enterText(find.byType(TextField).at(4), '5');
    await tester.pumpAndSettle();
    await tap(tester, more('Sets'));
    expect(rows(tester), [
      'Set 1 77.5 kg × 9',
      'Set 2 80 kg × 8',
      'Set 3 92.5 kg × 5',
      'Set 4 80 kg × 8',
      'Set 5 80 kg × 8',
    ]);
    await tapText(tester, 'Save');
    expect(find.byType(ChangePlanPage), findsOneWidget);
    expect(await stored(), '5 sets: 77.5/80/92.5/80/80 kg × 9/8/5/8/8');

    // It opens as it was left, and one more tap opens and closes a set.
    await tapText(tester, 'Bench press');
    expect(rows(tester), hasLength(5));
    expect(find.byType(TextField), findsNWidgets(4));
    await tapText(tester, 'Set 1');
    expect(find.byType(TextField), findsNWidgets(2));
    await back(tester);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a double tap on a set or on the switch counts once', (
    tester,
  ) async {
    await open(tester);
    await lookAt(tester);
    await tester.tap(eachSwitch);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(eachSwitch, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(rows(tester), hasLength(4));
    final second = find.text('Set 2');
    await tester.ensureVisible(second);
    await lookAt(tester);
    await tester.tap(second);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(second, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(more('Set 2: Weight'), findsOneWidget);
  });

  testWidgets('a set taken away and added again has its numbers', (
    tester,
  ) async {
    await open(tester, filled: true);
    await tap(tester, less('Sets'));
    await tap(tester, less('Sets'));
    expect(rows(tester), ['Set 1 60 kg × 12', 'Set 2 70 kg × 10']);
    await tap(tester, more('Sets'));
    expect(rows(tester).last, 'Set 3 80 kg × 8');
    // Typed: "1" on the way to "12" takes nothing away for good.
    await tester.enterText(find.byType(TextField).first, '1');
    await tester.enterText(find.byType(TextField).first, '12');
    await tester.pumpAndSettle();
    expect(rows(tester), hasLength(12));
    expect(rows(tester)[2], 'Set 3 80 kg × 8');
    expect(rows(tester)[11], 'Set 12 70 kg × 10');
    await tester.enterText(find.byType(TextField).first, '4');
    await tester.pumpAndSettle();
    await back(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(await stored(), '4 sets: 60/70/80/70 kg × 12/10/8/10');
  });

  group('switched off', () {
    const same = 'All 4 sets are now 80 kg × 8';

    testWidgets('it says what the sets are now, and "Undo" or the switch '
        'bring the others back', (tester) async {
      await open(tester, filled: true);
      for (final undo in [find.text('Undo'), eachSwitch]) {
        await tap(tester, eachSwitch);
        expect(find.text(same), findsOneWidget);
        expect(rows(tester), isEmpty);
        await tap(tester, undo);
        expect(rows(tester).first, 'Set 1 60 kg × 12');
        expect(find.text(same), findsNothing);
      }
      // Nothing has changed.
      await back(tester);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('new numbers count from then on; going back takes all back', (
      tester,
    ) async {
      await open(tester, filled: true);
      await tap(tester, eachSwitch);
      await tap(tester, more('Weight'));
      expect(find.text(same), findsNothing);
      await tap(tester, eachSwitch);
      expect(rows(tester).toSet().length, 4);
      expect(rows(tester).first, 'Set 1 82.5 kg × 8');
      await back(tester);
      expect(await stored(), '4 sets, 82.5 kg × 8');
      await tapText(tester, 'Undo');
      expect(await stored(), '4 sets: 60/70/80/70 kg × 12/10/8/10');
    });

    testWidgets('an older pyramid does not come back later', (tester) async {
      await open(tester, filled: true);
      await tap(tester, less('Sets'));
      await tap(tester, less('Sets'));
      await tap(tester, less('Sets'));
      // One set: nothing to say.
      await tap(tester, eachSwitch);
      expect(find.text('Undo'), findsNothing);
      await tap(tester, eachSwitch);
      expect(rows(tester), ['Set 1 60 kg × 12']);
    });
  });

  testWidgets('going back keeps the goals and offers undo', (tester) async {
    await open(tester);
    await tap(tester, eachSwitch);
    await tap(tester, less('Set 1: Weight'));
    await back(tester);
    expect(await stored(), '4 sets: 77.5/80/80/80 kg × 8');
    await tapText(tester, 'Undo');
    expect(await stored(), '4 sets, 80 kg × 8');
  });

  testWidgets('leaving the app stores the goals', (tester) async {
    await open(tester);
    await tap(tester, eachSwitch);
    await tap(tester, less('Set 1: Weight'));
    void go(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    go(AppLifecycleState.inactive);
    go(AppLifecycleState.hidden);
    await tester.pumpAndSettle();
    expect(await stored(), '4 sets: 77.5/80/80/80 kg × 8');
    go(AppLifecycleState.inactive);
    go(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tap(tester, more('Set 1: Weight'));
    await back(tester);
    expect(await stored(), '4 sets, 80 kg × 8');
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('weights that differ stay in their plan, and the page says so', (
    tester,
  ) async {
    const inAll = 'Use this weight in all my plans';
    await open(tester);
    await tapText(tester, inAll);
    await tap(tester, eachSwitch);
    // Still the same in every set.
    expect(find.text(inAll), findsOneWidget);
    await tap(tester, more('Set 1: Weight'));
    expect(find.text(inAll), findsNothing);
    expect(find.text(texts.plansOnlyHere), findsOneWidget);
    await tapText(tester, 'Save');
    expect(await stored(), '4 sets: 82.5/80/80/80 kg × 8');
    expect(await stored('full_bench_press'), '3 sets, 70 kg × 10');

    // The same again: the switch is back, still on, and holds.
    await tapText(tester, 'Bench press');
    await tap(tester, eachSwitch);
    expect(
      tester.widget<AppSwitchRow>(find.widgetWithText(AppSwitchRow, inAll)).on,
      isTrue,
    );
    await tapText(tester, 'Save');
    expect(await stored('full_bench_press'), '3 sets, 82.5 kg × 10');
  });

  testWidgets('seconds, and nothing about weights', (tester) async {
    await open(tester, exercise: 'Plank', plan: 'kinds');
    await tap(tester, eachSwitch);
    await tap(tester, more('Set 1: Seconds'));
    expect(find.text(texts.plansOnlyHere), findsNothing);
    await tapText(tester, 'Save');
    expect(await stored('kinds_plank'), '3 sets: 50/45/45 seconds');
  });

  testWidgets('a screen reader hears each set, and whether it is open', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester, filled: true);
    expect(
      tester.getSemantics(find.text('Set 1')),
      isSemantics(
        label: 'Set 1\n60 kg × 12',
        isButton: true,
        hasExpandedState: true,
        isExpanded: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Set 2')),
      isSemantics(
        label: 'Set 2\n70 kg × 10',
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    handle.dispose();
  });

  testWidgets('on the plan page a screen reader hears set by set', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester, filled: true);
    await back(tester);
    await tester.pumpAndSettle();
    AppRoute.plan
        .open<void>(
          tester.element(find.byType(Scaffold).last),
          argument: 'push',
        )
        .ignore();
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(
        RegExp(
          'Incline press\n3 sets: Set 1: 60 kg × 10; '
          'Set 2: 60 kg × 8; Set 3: 60 kg × 6',
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  for (final language in languages) {
    testWidgets('320 wide with the largest text, $language', (tester) async {
      setPhone(
        tester,
        size: const Size(320, 568),
        language: language,
        textScale: 2,
      );
      services = await openServices(
        tester,
        fill: (writer) async {
          await fillEditorPlans(writer);
          await fillDifferentSets(writer);
        },
      );
      await startApp(tester, services: services);
      await openPage(
        tester,
        const PlanExercisePage(),
        argument: 'push_bench_press',
      );
      expectNothingCutOff(tester);
      await expectEverythingInReach(tester);
      await tap(tester, eachSwitch);
      expectNothingCutOff(tester);
      await expectEverythingInReach(tester);
    });
  }

  test('short and true in words', () {
    Effort kilos(int? kilos, int reps) =>
        Effort(weightGrams: kilos == null ? null : kilos * 500, reps: reps);
    final own = SetGoals.each([kilos(80, 12), kilos(105, 10), kilos(120, 10)]);
    expect(
      plain(AppLocalizationsDe().goals(own)),
      '3 Sätze: 40/52,5/60 kg × 12/10/10',
    );
    expect(
      plain(AppLocalizationsPl().goals(own)),
      '3 serie: 40/52,5/60 kg × 12/10/10',
    );
    // No weight yet in one of them.
    expect(
      plain(texts.goals(SetGoals.each([kilos(null, 8), kilos(80, 8)]))),
      '2 sets: –/40 kg × 8',
    );
    expect(
      plain(
        AppLocalizationsPl().goals(
          SetGoals.each(const [Effort(reps: 12), Effort(reps: 2)]),
        ),
      ),
      '2 serie: powtórzenia: 12/2',
    );
    expect(texts.goalsSpoken(SetGoals.same(3, kilos(80, 8))), isNull);
  });
}
