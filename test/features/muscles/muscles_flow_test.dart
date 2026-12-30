// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/muscles/current_split.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/features/exercises/exercise_page.dart';
import 'package:jolokilo/features/exercises/pick_exercise_page.dart';
import 'package:jolokilo/features/muscles/often_page.dart';
import 'package:jolokilo/features/plans/new_plan_page.dart';
import 'package:jolokilo/features/plans/plans_page.dart';
import 'package:jolokilo/pictures/body_picture.dart';
import 'package:jolokilo/pictures/muscle.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'sample_split.dart';

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await lookAt(tester);
}

Future<AppServices> _open(
  WidgetTester tester, {
  Future<void> Function(Writer writer) fill = fillSplit,
}) async {
  final services = await openServices(tester, fill: fill);
  await startApp(tester, services: services);
  await _tap(
    tester,
    find
        .descendant(of: find.byType(AppTabBar), matching: find.byType(InkWell))
        .at(1),
  );
  return services;
}

MuscleMark? _mark(WidgetTester tester, Muscle muscle) =>
    tester.widget<BodyPicture>(find.byType(BodyPicture)).marks[muscle];

Future<Map<String, int>> _times(AppServices services) async => {
  for (final it in await services.database.read.all(Plans.table))
    it.id: it.timesPerWeek,
};

void main() {
  testWidgets('"Change" sets how often, and the picture follows', (
    tester,
  ) async {
    final services = await _open(tester);
    expect(_mark(tester, Muscle.chest), MuscleMark.enough);
    expect(_mark(tester, Muscle.abs), MuscleMark.little);
    expect(_mark(tester, Muscle.calves), MuscleMark.notTrained);

    await _tap(tester, find.text('Change'));
    await tester.enterText(find.byType(TextField).at(0), '5');
    await tester.enterText(find.byType(TextField).at(1), '0');
    await _tap(tester, find.text('Save'));
    expect(find.byType(OftenPage), findsNothing);
    expect(await _times(services), {'push': 5, 'pull': 0, 'legs': 2});
    expect(_mark(tester, Muscle.chest), MuscleMark.lot);
    expect(_mark(tester, Muscle.lats), MuscleMark.notTrained);
    expect(
      find.text('Counted a week: Push 5 times, Pull 0 times, Legs twice'),
      findsOneWidget,
    );
  });

  testWidgets('going back stores too, and "Undo" takes it back', (
    tester,
  ) async {
    final services = await _open(tester);
    await _tap(tester, find.text('Change'));
    await _tap(tester, find.byType(InkWell).at(1));
    expect((await _times(services))['push'], 2);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(OftenPage), findsNothing);
    final changed = await _times(services);
    expect(changed, isNot({'push': 2, 'pull': 2, 'legs': 2}));
    await lookAt(tester);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(await _times(services), {'push': 2, 'pull': 2, 'legs': 2});
  });

  testWidgets('"Change" takes an older "Undo" away', (tester) async {
    final services = await _open(tester);
    await _tap(tester, find.text('Change'));
    await tester.enterText(find.byType(TextField).first, '5');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await lookAt(tester);
    expect(find.text('Undo'), findsOneWidget);

    await _tap(tester, find.text('Change'));
    expect(find.byType(OftenPage), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(find.text('5'), findsOneWidget);
    await _tap(tester, find.text('Save'));
    expect((await _times(services))['push'], 5);
  });

  testWidgets('"Save" stores what the page shows, whatever is stored', (
    tester,
  ) async {
    final services = await _open(tester);
    await _tap(tester, find.text('Change'));
    await services.database.setTimesPerWeek({'push': 5});
    await tester.pumpAndSettle();
    expect(find.text('5'), findsNothing);
    await _tap(tester, find.text('Save'));
    expect((await _times(services))['push'], 2);
  });

  testWidgets('says that a plan is at 0, also beside an empty plan', (
    tester,
  ) async {
    await _open(
      tester,
      fill: (writer) => fillSplit(
        writer,
        plans: const {
          'push': ('Push', {'press': 3}),
          'new': ('New', {}),
        },
        times: const {'push': 0},
      ),
    );
    expect(find.textContaining('set to 0 times a week'), findsOneWidget);
    expect(find.text('Show exercises'), findsNothing);
  });

  testWidgets('a very long folder name does not break inside a word', (
    tester,
  ) async {
    setPhone(tester, size: const Size(320, 568), textScale: 2);
    await _open(
      tester,
      fill: (writer) => fillSplit(
        writer,
        folderName: 'Ganzkörpertraining Fitnessstudio Winterhalbjahr',
      ),
    );
    await _tap(tester, find.text('Change'));
    expect(find.byType(OftenPage), findsOneWidget);
    expectNothingCutOff(tester);
  });

  testWidgets('going back without a change says nothing', (tester) async {
    await _open(tester);
    await _tap(tester, find.text('Change'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(OftenPage), findsNothing);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('a call does not lose the numbers', (tester) async {
    final services = await _open(tester);
    await _tap(tester, find.text('Change'));
    await tester.enterText(find.byType(TextField).first, '4');
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect((await _times(services))['push'], 4);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    // Back to where it was before the call: "Undo" is not needed.
    await tester.enterText(find.byType(TextField).first, '2');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect((await _times(services))['push'], 2);
  });

  testWidgets('"Show exercises" closes the gap in the chosen plan', (
    tester,
  ) async {
    final services = await _open(tester);
    expect(find.text('Not trained: side abs and calves'), findsOneWidget);
    await _tap(tester, find.text('Show exercises'));
    await _tap(tester, find.text('Legs').last);
    expect(find.byType(PickExercisePage), findsOneWidget);
    final chosen = [
      for (final it in tester.widgetList<AppChip>(find.byType(AppChip)))
        if (it.chosen ?? false) it.label,
    ];
    expect(chosen, ['Belly', 'Side abs']);

    await _tap(tester, find.text('My gap'));
    expect(find.byType(ExercisePage), findsOneWidget);
    await _tap(tester, find.text('Take this exercise'));
    await tester.binding.handlePopRoute();
    await lookAt(tester);
    expect(find.byType(PickExercisePage), findsNothing);
    expect(
      [
        for (final it in await services.database.read.all(
          PlanExercises.table,
          where: [PlanExercises.exerciseId('gap')],
        ))
          it.planId,
      ],
      ['legs'],
    );
    expect(find.text('Every muscle is trained'), findsOneWidget);
    expect(find.text('Show exercises'), findsNothing);
  });

  testWidgets('with a single plan there is nothing to ask', (tester) async {
    await _open(
      tester,
      fill: (writer) => fillSplit(
        writer,
        plans: const {
          'push': ('Push', {'press': 3}),
        },
        timesOfAll: 1,
      ),
    );
    expect(find.text('Counted a week: Push once'), findsOneWidget);
    await _tap(tester, find.text('Show exercises'));
    expect(find.byType(PickExercisePage), findsOneWidget);
  });

  testWidgets('follows what happens elsewhere', (tester) async {
    final services = await _open(tester);
    final store = PlanStore(services.database);
    await store.binPlan('push');
    await tester.pumpAndSettle();
    expect(_mark(tester, Muscle.chest), MuscleMark.notTrained);
    expect(find.text('Counted: each plan twice a week'), findsOneWidget);
    await store.trainNow('other');
    await tester.pumpAndSettle();
    expect(find.text('There is no plan in “Holiday”.'), findsOneWidget);
    await _tap(tester, find.text('Add a plan'));
    expect(find.byType(NewPlanPage), findsOneWidget);
  });

  testWidgets('without a marked folder it leads to the folders', (
    tester,
  ) async {
    await _open(tester, fill: (writer) => fillSplit(writer, isCurrent: false));
    await _tap(tester, find.text('Plans and folders'));
    expect(find.byType(PlansPage), findsOneWidget);
  });

  testWidgets('without any plan it leads to a new one', (tester) async {
    await _open(tester, fill: fillOnlyBin);
    await _tap(tester, find.text('New plan'));
    expect(find.byType(NewPlanPage), findsOneWidget);
  });

  testWidgets('names the exercises that are not checked yet', (tester) async {
    await _open(tester);
    expect(
      find.textContaining(
        'The muscles of 3 exercises are not checked yet: '
        'Sit-Up, Cable Hip Adduction, Seated Good Mornings.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a screen reader hears every muscle and the buttons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    expect(
      find.bySemanticsLabel(
        RegExp('Not trained: Side abs, Calves.*A little: Abs, Lower back'),
      ),
      findsOneWidget,
    );
    final change = find.bySemanticsLabel('Change how often you train');
    await tester.ensureVisible(change);
    await tester.pumpAndSettle();
    tester.semantics.performAction(
      find.semantics.byLabel('Change how often you train'),
      SemanticsAction.tap,
    );
    await tester.pumpAndSettle();
    expect(find.byType(OftenPage), findsOneWidget);
    for (final name in [
      'Push, times a week: more',
      'Legs, times a week: less',
    ]) {
      expect(find.bySemanticsLabel(name), findsOneWidget);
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
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
        await _tap(
          tester,
          find.byWidgetPredicate((it) => it is AppButton && !it.wide),
        );
        expect(find.byType(OftenPage), findsOneWidget);
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
      }
    });
  }
}
