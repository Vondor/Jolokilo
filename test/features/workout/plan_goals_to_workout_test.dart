// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/progress/test_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';
import 'package:jolokilo/features/exercises/exercise_texts.dart';
import 'package:jolokilo/features/plans/goal_texts.dart';
import 'package:jolokilo/features/plans/plan_exercise_page.dart';
import 'package:jolokilo/features/plans/plan_page.dart';
import 'package:jolokilo/features/progress/exercise_progress_page.dart';
import 'package:jolokilo/features/workout/parts/sets_table.dart';
import 'package:jolokilo/features/workout/rest/rest_texts.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/platform/rest/rest_notice.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../progress/samples.dart' show flat, train;
import '../rest/samples.dart';
import 'samples.dart';

const _bench = 'bench_press';
final _pyramid = [kilos(40, 12), kilos(50, 10), kilos(60, 8)];

/// Goals made on the pages of a plan, then trained on the pages of a workout.
void main() {
  late AppServices services;
  late Clock clock;
  late PretendedSignal signal;
  late AppLocalizations texts;

  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  /// Taps as somebody who looks first. The page of a rest is left at once.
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

  /// Opens the page of the plan, as a tap in the list of plans does.
  Future<void> openPlan(WidgetTester tester, String plan) async {
    AppRoute.plan
        .open<void>(tester.element(find.byType(Scaffold).last), argument: plan)
        .ignore();
    await lookAt(tester);
  }

  Future<void> start(
    WidgetTester tester, {
    String plan = 'push',
    String language = 'en',
  }) async {
    setPhone(tester, language: language);
    signal = PretendedSignal();
    (services, clock) = await openWorkouts(
      tester,
      past: false,
      restSignal: signal,
    );
    await startApp(tester, services: services);
    await openPlan(tester, plan);
    texts = AppLocalizations.of(tester.element(find.byType(PlanPage)));
  }

  /// From the page of the plan to one of its exercises.
  Future<void> openExercise(WidgetTester tester, String exercise) async {
    await tap(tester, texts.plansChange);
    final list = await services.exerciseList;
    await tap(tester, list.byKey[exercise]!.nameIn(texts.localeName));
    expect(find.byType(PlanExercisePage), findsOneWidget);
  }

  Future<void> saveExercise(WidgetTester tester) async {
    await tap(tester, texts.commonSave);
    await tap(tester, texts.commonDone);
    expect(find.byType(PlanPage), findsOneWidget);
  }

  final eachSwitch = find.byType(AppSwitchRow);

  /// The rows of the list: "Set 1" and what stands beside it.
  List<(String, String)> rows(WidgetTester tester) => [
    for (final row in tester.widgetList<AppRow>(find.byType(AppRow)))
      if (row.value case Text(:final data?)) (row.title, data),
  ];

  /// Types [goals] into the open page: the first set is open already, the
  /// others are opened one after the other.
  Future<void> typeGoals(WidgetTester tester, List<Effort> goals) async {
    await tester.enterText(find.byType(TextField).first, '${goals.length}');
    await tester.pumpAndSettle();
    if (rows(tester).isEmpty) await tap(tester, eachSwitch.first);
    var field = 1;
    for (final (index, goal) in goals.indexed) {
      if (index > 0) await tap(tester, texts.workoutSet(index + 1));
      for (final number in [
        if (goal.weightGrams case final grams?) grams / 1000,
        ?goal.reps,
        ?goal.seconds,
      ]) {
        final target = find.byType(TextField).at(field++);
        await tester.ensureVisible(target);
        await tester.enterText(target, '$number'.replaceAll('.0', ''));
        await tester.pumpAndSettle();
      }
    }
    expect(rows(tester), [
      for (final (index, goal) in goals.indexed)
        (texts.workoutSet(index + 1), texts.effort(goal)),
    ]);
  }

  Future<void> beginWorkout(WidgetTester tester) async {
    await tap(tester, texts.plansStart);
    expect(find.byType(WorkoutPage), findsOneWidget);
  }

  /// The rest of the workout happens somewhere else.
  Future<void> endWorkout(WidgetTester tester, {int daysLater = 4}) async {
    clock.forward(minutes: 40);
    await finishRunning(services);
    clock.forward(days: daysLater);
    await startApp(tester, services: services);
    await openPlan(tester, 'push');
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

  String notice(RestWord word) =>
      signal.shown!.words[word]!.replaceAll('\u00a0', ' ');
  Future<PlanExercise> stored(String id) async =>
      (await services.database.read.one(PlanExercises.table, id))!;
  Future<SetGoals> goals(String id) async =>
      (await services.database.read.withGoals(await stored(id))).goals;

  testWidgets('a pyramid from the plan page is what the workout asks for', (
    tester,
  ) async {
    await start(tester);
    await openExercise(tester, _bench);
    await typeGoals(tester, _pyramid);
    await saveExercise(tester);
    expect(
      find.text(texts.goals(SetGoals.each(_pyramid))),
      findsOneWidget,
      reason: '3 sets: 40/50/60 kg × 12/10/8',
    );

    await beginWorkout(tester);
    expect(table(), [
      'Today', 'First time', //
      'Set 1', 'now', 'Goal: 40 kg × 12',
      'Set 2', 'Goal: 50 kg × 10',
      'Set 3', 'Goal: 60 kg × 8',
    ]);
    await tap(tester, 'Save set: 40 kg × 12');
    expect(notice(RestWord.countdownText), 'Next: Bench press, set 2 of 3');
    expect(notice(RestWord.overText), 'Bench press, set 2 of 3: 50 kg × 10');
    expect(notice(RestWord.doneButton), 'Done');
    expect(signal.shown!.done!.effort.isSameAs(_pyramid[1]), isTrue);
    await tap(tester, 'Save set: 50 kg × 10');
    expect(notice(RestWord.overText), 'Bench press, set 3 of 3: 60 kg × 8');
    await tap(tester, 'Save set: 60 kg × 8');
    // On to the next exercise, which still has one goal for all its sets.
    expect(notice(RestWord.overText), 'Incline press, set 1 of 3: 60 kg × 10');
    await tap(tester, 'Next: Incline press');
    expect(text('Goal in every set: 60 kg × 10'), findsOneWidget);

    await endWorkout(tester);
    await beginWorkout(tester);
    for (final (index, set) in _pyramid.indexed) {
      await tap(tester, 'Same again: ${texts.effort(set)}');
      if (index == 2) break;
      expect(
        notice(RestWord.overText),
        'Bench press, set ${index + 2} of 3: '
        '${texts.effort(_pyramid[index + 1])}',
      );
      expect(notice(RestWord.doneButton), 'Done, same again');
    }
    final view = (await services.workouts.running())!;
    expect(view.exercises.first.setsDone, 3);
    expect(view.exercises.first.isBetter, isFalse);
  });

  group('last time was 42.5 kg instead of 40', () {
    Future<void> trained(WidgetTester tester) async {
      await start(tester);
      await openExercise(tester, _bench);
      await typeGoals(tester, _pyramid);
      await saveExercise(tester);
      clock.forward(minutes: 5);
      await startPlan(services, 'push');
      for (final set in [kilos(42.5, 12), kilos(52.5, 10), kilos(62.5, 8)]) {
        await services.workouts.next(0, set);
      }
      await endWorkout(tester);
    }

    testWidgets('it counts as long as the plan stays as it is', (tester) async {
      await trained(tester);
      // Looked at, but nothing changed; and a longer rest is no other goal.
      await openExercise(tester, _bench);
      await tap(tester, find.bySemanticsLabel('Rest: more'));
      await saveExercise(tester);
      await beginWorkout(tester);
      expect(text('Same again: 42.5 kg × 12'), findsOneWidget);
    });

    testWidgets('after other goals on the plan page the plan goes first', (
      tester,
    ) async {
      await trained(tester);
      await openExercise(tester, _bench);
      await tap(tester, texts.workoutSet(3));
      await tap(tester, find.bySemanticsLabel('Set 3: Weight: more'));
      await saveExercise(tester);
      await beginWorkout(tester);
      expect(table().sublist(2), [
        'Set 1', 'now', 'Goal: 40 kg × 12', '42.5 kg × 12', //
        'Set 2', 'Goal: 50 kg × 10', '52.5 kg × 10',
        'Set 3', 'Goal: 62.5 kg × 8', '62.5 kg × 8',
      ]);
      await tap(tester, 'Save set: 40 kg × 12');
      expect(notice(RestWord.overText), 'Bench press, set 2 of 3: 50 kg × 10');
      await tap(tester, 'Save set: 50 kg × 10');
      expect(text('Save set: 62.5 kg × 8'), findsOneWidget);
    });

    testWidgets('all sets the same again: the plan goes first, too', (
      tester,
    ) async {
      await trained(tester);
      await openExercise(tester, _bench);
      await tap(tester, eachSwitch.first);
      await saveExercise(tester);
      expect(find.text('3 sets, 60 kg × 8'), findsOneWidget);
      await beginWorkout(tester);
      expect(text('Goal in every set: 60 kg × 8'), findsOneWidget);
      await tap(tester, 'Save set: 60 kg × 8');
      final set = (await services.workouts.running())!.open!.sets.single;
      expect(set.isWarmup, isFalse);
    });

    testWidgets('"Undo" on the plan page brings last time back', (
      tester,
    ) async {
      await trained(tester);
      await openExercise(tester, _bench);
      await tap(tester, find.bySemanticsLabel('Set 1: Weight: less'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect((await goals('push $_bench')).of(1).weightGrams, 37500);
      await tap(tester, 'Undo');
      await tap(tester, texts.commonDone);
      await beginWorkout(tester);
      expect(text('Same again: 42.5 kg × 12'), findsOneWidget);
      expect(table(), contains('Goal: 40 kg × 12'));
    });
  });

  testWidgets('seconds: the same way through', (tester) async {
    await start(tester, plan: 'home');
    await openExercise(tester, 'plank');
    const held = [
      Effort(seconds: 60),
      Effort(seconds: 45),
      Effort(seconds: 30),
    ];
    await typeGoals(tester, held);
    // A rest between the sets, so that there is a notification.
    await tap(tester, find.bySemanticsLabel('Rest: more'));
    await saveExercise(tester);
    await beginWorkout(tester);
    final view = (await services.workouts.running())!;
    await services.workouts.openExercise(view.exercises.last.exercise.id);
    await tester.pumpAndSettle();
    expect(table(), [
      'Today', 'First time', //
      'Set 1', 'now', 'Goal: 60 seconds',
      'Set 2', 'Goal: 45 seconds',
      'Set 3', 'Goal: 30 seconds',
    ]);
    await tap(tester, 'Save set: 60 seconds');
    expect(notice(RestWord.overText), 'Plank, set 2 of 3: 45 seconds');
    await tap(tester, 'Save set: 45 seconds');
    await tap(tester, 'Save set: 30 seconds');
    expect(table().sublist(1), [
      'Set 1', '60 s', 'Goal: 60 seconds', //
      'Set 2', '45 s', 'Goal: 45 seconds',
      'Set 3', '30 s', 'Goal: 30 seconds',
    ]);
  });

  testWidgets('sets made different during a test of 8 weeks: the workout '
      'follows the plan, and the end of the test leaves it alone', (
    tester,
  ) async {
    await start(tester);
    await services.database.write((it) => train(it, _bench, flat));
    Future<void> progress() async {
      AppRoute.exerciseProgress
          .open<void>(
            tester.element(find.byType(Scaffold).last),
            argument: _bench,
          )
          .ignore();
      await lookAt(tester);
      expect(find.byType(ExerciseProgressPage), findsOneWidget);
    }

    await progress();
    await tap(tester, texts.tryWhat);
    await tap(tester, texts.tryStart);
    expect((await goals('push $_bench')).sets, 5);
    await startApp(tester, services: services);
    await openPlan(tester, 'push');
    await openExercise(tester, _bench);
    final own = [..._pyramid, kilos(70, 6), kilos(80, 8)];
    await typeGoals(tester, own);
    await saveExercise(tester);
    await beginWorkout(tester);
    expect(table().where((it) => it.startsWith('Goal')), [
      for (final it in own) 'Goal: ${texts.effort(it)}',
    ]);
    for (final it in own) {
      await tap(tester, 'Save set: ${texts.effort(it)}');
    }
    final done = (await services.workouts.running())!.exercises.first;
    expect(done.setsDone, 5);
    await endWorkout(tester, daysLater: 57);

    final ExerciseList list = await services.exerciseList;
    final store = TestStore(services.database, now: clock.call);
    final test = (await store.read(_bench, list))!.test!;
    await store.end(test, goBack: true);
    final after = await goals('push $_bench');
    expect(
      [for (final it in after.each) texts.effort(it)],
      [for (final it in own) texts.effort(it)],
    );
  });

  for (final language in languages) {
    testWidgets('both pages use the same words, $language', (tester) async {
      await start(tester, language: language);
      await openExercise(tester, _bench);
      final own = [kilos(40, 12), kilos(52.5, 10), kilos(60, 8)];
      await typeGoals(tester, own);
      final onPlan = rows(tester);
      await saveExercise(tester);
      await beginWorkout(tester);
      final words = table();
      for (final (name, numbers) in onPlan) {
        final at = words.indexOf(name);
        expect(at, greaterThan(0), reason: '$name in $words');
        expect(words.skip(at).take(3), contains(texts.workoutGoal(numbers)));
      }
    });
  }
}
