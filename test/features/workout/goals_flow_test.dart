// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/features/workout/parts/sets_table.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/features/workout/workout_done_page.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'goal_samples.dart';
import 'samples.dart';

/// Workouts with a goal for each set through the real pages.
void main() {
  late AppServices services;
  late Clock clock;

  Future<void> start(WidgetTester tester, {required bool past}) async {
    setPhone(tester);
    (services, clock) = await openPyramid(tester, past: past);
    await startApp(tester, services: services);
    startWorkout(tester.element(find.byType(TabsPage)), 'pyramid').ignore();
    await tester.pumpAndSettle();
  }

  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );
  Future<void> tap(WidgetTester tester, Object what) async {
    final target = (what is String ? text(what) : what as Finder).last;
    await tester.ensureVisible(target);
    await lookAt(tester);
    await tester.tap(target);
    await tester.pumpAndSettle();
    clock.forward(seconds: 2);
    await tester.pump(const Duration(milliseconds: 1100));
    await leaveRest(tester);
  }

  /// The words of the table, as somebody reads them.
  List<String> table() => [
    for (final it
        in find
            .descendant(
              of: find.byType(SetsTable),
              matching: find.byType(RichText),
            )
            .evaluate())
      (it.widget as RichText).text.toPlainText().replaceAll('\u00a0', ' '),
  ];

  testWidgets('the first time: every goal is there, three taps do it', (
    tester,
  ) async {
    await start(tester, past: false);
    expect(table(), [
      'Today', 'First time', //
      'Set 1', 'now', 'Goal: 40 kg × 12',
      'Set 2', 'Goal: 50 kg × 10',
      'Set 3', 'Goal: 60 kg × 8',
    ]);
    expect(find.textContaining('Goal in every set'), findsNothing);
    await tap(tester, 'Save set: 40 kg × 12');
    await tap(tester, 'Save set: 50 kg × 10');
    await tap(tester, 'Save set: 60 kg × 8');
    expect(table().sublist(1), [
      'Set 1', '40 kg × 12', 'Goal: 40 kg × 12', //
      'Set 2', '50 kg × 10', 'Goal: 50 kg × 10',
      'Set 3', '60 kg × 8', 'Goal: 60 kg × 8',
    ]);
    expect(text('One more set'), findsOneWidget);
    await tap(tester, 'One more set');
    // Nothing is planned for it.
    expect(table().last, 'now');
    await tap(tester, 'Same again: 60 kg × 8');
    expect(table().sublist(table().length - 2), ['Set 4', '60 kg × 8']);
  });

  testWidgets('a set can be changed while training, the goal stays beside it', (
    tester,
  ) async {
    await start(tester, past: true);
    expect(table(), [
      'Today', 'Last time, 24 Dec', //
      'Set 1', 'now', 'Goal: 40 kg × 12', '40 kg × 12',
      'Set 2', 'Goal: 50 kg × 10', '52.5 kg × 10',
      'Set 3', 'Goal: 60 kg × 8', '60 kg × 8',
    ]);
    await tap(tester, 'Change the numbers');
    expect(text('Goal: 40 kg × 12'), findsOneWidget);
    await tap(
      tester,
      find
          .byWidgetPredicate((it) => it is AppIcon && it.icon == AppIcons.plus)
          .last,
    );
    await tap(tester, 'Save set');
    final done = (await services.workouts.running())!.open!.sets.single;
    expect(done.isBetter, isTrue);
    expect(table().sublist(2, 6), [
      'Set 1',
      '40 kg × ${done.set.done.reps}',
      'Goal: 40 kg × 12',
      '40 kg × 12',
    ]);
    await tap(tester, 'Same again: 52.5 kg × 10');
    await tap(tester, 'Same again: 60 kg × 8');
    // The last one of the pyramid the other way round is by far the lightest.
    await tap(tester, 'Next: Squat');
    for (final set in ['102.5 kg × 6', '92.5 kg × 8', '82.5 kg × 10']) {
      await tap(tester, 'Same again: $set');
    }
    await tap(tester, 'Same again: 72.5 kg × 12');
    await tap(tester, 'Next: Dips');
    expect(table().sublist(2, 6), ['Set 1', 'now', 'Goal: 12 reps', '12 reps']);
    for (final reps in [12, 10, 8]) {
      await tap(tester, 'Same again: $reps reps');
    }
    await tap(tester, 'Next: Side raise');
    expect(text('Goal in every set: 10 kg × 12'), findsOneWidget);
    await tap(tester, 'Same again: 10 kg × 12');
    await tap(tester, 'Same again: 10 kg × 12');
    await tap(tester, 'Finish workout');
    expect(find.byType(WorkoutDonePage), findsOneWidget);
    final view = (await services.workouts.past(limit: 1)).single;
    expect(view.sets, 12);
    expect(find.textContaining('last time 40 kg × 12'), findsOneWidget);
  });

  testWidgets('somebody who listens hears what each number is', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester, past: true);
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Set 2\nGoal: 50.kg.×.10\nLast time: 52\.5 kg × 10$'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
