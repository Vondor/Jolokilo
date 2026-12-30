// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/progress/exercise_progress_page.dart';
import 'package:jolokilo/features/progress/no_change_page.dart';
import 'package:jolokilo/features/progress/test_result_page.dart';
import 'package:jolokilo/features/workout/workout_done_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/time_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'samples.dart';
import 'try_samples.dart';

const _bench = 'bench_press';

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).hitTestable().first);
  await tester.tap(find.text(text).hitTestable().first);
  await lookAt(tester);
}

Future<int> _setsOf(AppServices services, String place) async =>
    (await services.database.read.one(PlanExercises.table, place))!.sets;

Future<void> _fillFlat(Writer writer) async {
  await train(writer, _bench, flat);
  await addPlan(writer, 'Push');
}

Future<void> _fillOver(Writer writer, {double to = 90, int sets = 5}) async {
  await addPlan(writer, 'Push', sets: 5);
  await trainAroundTest(writer, to: to, sets: sets);
  await addTest(writer, daysAgo: 56);
}

void main() {
  testWidgets('from the chart to a test, and back with "Undo"', (tester) async {
    setPhone(tester);
    final services = await openProgress(tester, fill: _fillFlat);
    await startApp(tester, services: services);
    await openPage(tester, const ExerciseProgressPage(), argument: _bench);
    await _tap(tester, 'What can I try?');
    expect(find.text('You’re not getting stronger here'), findsOneWidget);
    expect(find.text('Push: 5 sets instead of 4'), findsOneWidget);
    await _tap(tester, 'Suggest something else');
    expect(find.text('Try a little more weight'), findsOneWidget);
    expect(find.text('Push: 82.5 kg instead of 80 kg'), findsOneWidget);
    await _tap(tester, 'Suggest something else');
    expect(find.text('Push: 3 sets instead of 4'), findsOneWidget);
    await _tap(tester, 'Suggest something else');
    expect(await _setsOf(services, 'Push $_bench'), 4);
    await _tap(tester, 'Try it for 8 weeks');
    expect(find.byType(NoChangePage), findsNothing);
    expect(await _setsOf(services, 'Push $_bench'), 5);
    expect(
      find.textContaining('You see the result from 23 Feb 2027 on'),
      findsOneWidget,
    );
    expect(find.text('What can I try?'), findsNothing);
    await tester.tap(find.text('Undo'));
    await lookAt(tester);
    expect(await _setsOf(services, 'Push $_bench'), 4);
    expect(find.text('What can I try?'), findsOneWidget);
  });

  testWidgets('a test can be stopped, only after a question', (tester) async {
    setPhone(tester);
    final services = await openProgress(
      tester,
      fill: (writer) async {
        await train(writer, _bench, flat);
        await addPlan(writer, 'Push', sets: 5);
        await addTest(writer, daysAgo: 10);
      },
    );
    await startApp(tester, services: services);
    await openPage(tester, const ExerciseProgressPage(), argument: _bench);
    await _tap(tester, 'Stop the test');
    await _tap(tester, 'Go on with the test');
    expect(find.text('Stop the test'), findsOneWidget);
    await _tap(tester, 'Stop the test');
    await _tap(tester, 'Go back to 4 sets');
    expect(find.text('Your 8-week test'), findsNothing);
    expect(await _setsOf(services, 'Push $_bench'), 4);
  });

  testWidgets('after a workout one question, which can be put off', (
    tester,
  ) async {
    setPhone(tester);
    final services = await openProgress(
      tester,
      fill: (writer) async {
        await _fillFlat(writer);
        await train(writer, 'squat', flat);
        // Both exercises stand still in the last workout.
        await writer.change(WorkoutExercises.table, 'squat.15', [
          WorkoutExercises.workoutId('$_bench.15'),
          WorkoutExercises.position(1),
        ]);
      },
    );
    await startApp(tester, services: services);
    await openPage(tester, const WorkoutDonePage(), argument: '$_bench.15');
    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('See a suggestion'), findsOneWidget);
    // "Done" is there all the time.
    expect(find.text('Done').hitTestable(), findsOneWidget);
    await _tap(tester, 'Not now');
    // No other question follows, not even about the squat.
    expect(find.text('See a suggestion'), findsNothing);
    // After another workout it is the turn of the squat.
    await openPage(tester, const WorkoutDonePage(), argument: '$_bench.15');
    expect(find.text('Squat'), findsOneWidget);
    await _tap(tester, 'See a suggestion');
    await _tap(tester, 'I’m fine with this');
    expect(find.byType(NoChangePage), findsNothing);
    expect(find.text('See a suggestion'), findsNothing);
    final answers = await services.database.read.all(ProgressAnswers.table);
    expect(
      {for (final it in answers) it.exerciseId: it.askAgainDay},
      {_bench: '2027-01-05', 'squat': '2027-03-30'},
    );
  });

  testWidgets('it helped: before and now, keep or go back', (tester) async {
    setPhone(tester);
    final services = await openProgress(tester, fill: _fillOver);
    await startApp(tester, services: services);
    await openPage(tester, const ExerciseProgressPage(), argument: _bench);
    await _tap(tester, 'See the result');
    expect(find.text('You got stronger'), findsOneWidget);
    expect(find.text('100 kg'), findsOneWidget);
    expect(find.text('113 kg'), findsOneWidget);
    expect(find.text('4 sets'), findsOneWidget);
    expect(find.text('5 sets'), findsOneWidget);
    expect(find.textContaining('can’t be sure'), findsOneWidget);
    final chart = tester.widget<TimeChart>(find.byType(TimeChart).last);
    expect(chart.mark!.day, '2026-11-03');
    expect(chart.before!.end.day, '2026-11-03');
    expect(chart.trend!.start.day, '2026-12-02');
    expect(
      tester
          .widget<AppButton>(find.byType(AppButton).hitTestable().first)
          .label,
      'Keep the extra set',
    );
    await _tap(tester, 'Go back to 4 sets');
    expect(find.byType(TestResultPage), findsNothing);
    expect(await _setsOf(services, 'Push $_bench'), 4);
    await tester.tap(find.text('Undo'));
    await lookAt(tester);
    expect(await _setsOf(services, 'Push $_bench'), 5);
    expect(find.text('See the result'), findsOneWidget);
  });

  testWidgets('what the user does is not what the plan says', (tester) async {
    setPhone(tester);
    final services = await openProgress(
      tester,
      fill: (writer) async {
        await addPlan(
          writer,
          'Push',
          sets: 3,
          target: const Effort(weightGrams: 60000, reps: 10),
        );
        await train(writer, _bench, flat, plan: 'Push');
      },
    );
    await startApp(tester, services: services);
    await openPage(tester, const NoChangePage(), argument: _bench);
    expect(
      find.text(
        'Push: 5 sets instead of 3 '
        '(your last 3 workouts had at least 4 sets)',
      ),
      findsOneWidget,
    );
    await _tap(tester, 'Suggest something else');
    expect(
      find.text(
        'Push: 82.5\u00a0kg\u00a0×\u00a08 instead of 60\u00a0kg\u00a0×\u00a010 '
        '(you last did 80\u00a0kg\u00a0×\u00a08)',
      ),
      findsOneWidget,
    );
  });

  testWidgets('going back says what it leaves alone, and what is put away', (
    tester,
  ) async {
    setPhone(tester);
    final services = await openProgress(
      tester,
      fill: (writer) async {
        await _fillOver(writer);
        await addPlan(writer, 'Chest', sets: 2);
        await addTest(writer, daysAgo: 56, place: 'Chest $_bench');
        await writer.change(Plans.table, 'Push', [Plans.archived(today.utc)]);
      },
    );
    await startApp(tester, services: services);
    await openPage(tester, const TestResultPage(), argument: _bench);
    expect(
      find.text(
        'Going back changes your plan: '
        'Push (in the archive): 4 sets instead of 5.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('began, in: Chest.'), findsOneWidget);
    await _tap(tester, 'Go back to 4 sets');
    expect(
      find.text('Done. What you changed yourself stays as it is.'),
      findsOneWidget,
    );
    expect(await _setsOf(services, 'Push $_bench'), 4);
    expect(await _setsOf(services, 'Chest $_bench'), 2);
  });

  testWidgets('stronger never shows the same number twice', (tester) async {
    setPhone(tester);
    final services = await openProgress(
      tester,
      fill: (writer) async {
        await train(writer, 'dips', [
          for (var i = 0; i < 16; i++) (112 - i * 7 ~/ 2, 0, 11 + i % 2),
        ], kind: ExerciseKind.reps);
        await train(
          writer,
          'dips',
          [for (var i = 1; i <= 16; i++) (56 - i * 7 ~/ 2, 0, 12)],
          kind: ExerciseKind.reps,
          prefix: 'test ',
          sets: 5,
        );
        await addTest(writer, daysAgo: 56, exercise: 'dips', place: null);
      },
    );
    await startApp(tester, services: services);
    await openPage(tester, const TestResultPage(), argument: 'dips');
    expect(find.text('You got stronger'), findsOneWidget);
    expect(find.text('11.5 reps'), findsOneWidget);
    expect(find.text('12 reps'), findsOneWidget);
  });

  testWidgets('honest if the change was never made', (tester) async {
    setPhone(tester);
    await startApp(
      tester,
      services: await openProgress(
        tester,
        fill: (writer) => _fillOver(writer, sets: 4),
      ),
    );
    await openPage(tester, const TestResultPage(), argument: _bench);
    expect(find.text('You got stronger'), findsOneWidget);
    expect(find.textContaining('don’t show the change'), findsOneWidget);
    expect(find.textContaining('may have helped'), findsNothing);
  });

  testWidgets('a plan that is gone leaves nothing to go back to', (
    tester,
  ) async {
    setPhone(tester);
    final services = await openProgress(
      tester,
      fill: (writer) async {
        await trainAroundTest(writer, to: 80);
        await addTest(writer, daysAgo: 56, place: null);
      },
    );
    await startApp(tester, services: services);
    await openPage(tester, const TestResultPage(), argument: _bench);
    expect(find.text('Can’t tell yet'), findsOneWidget);
    expect(find.textContaining('Go back'), findsNothing);
    await _tap(tester, 'Done');
    expect(find.byType(TestResultPage), findsNothing);
    final test = (await services.database.read.all(ProgressTests.table)).single;
    expect(test.ended, isNotNull);
  });

  testWidgets('pages without anything to show say so', (tester) async {
    setPhone(tester);
    await startApp(tester, services: await openProgress(tester));
    await openPage(tester, const NoChangePage(), argument: 'squat');
    expect(find.text('Nothing to try right now'), findsOneWidget);
    await openPage(tester, const TestResultPage(), argument: 'squat');
    expect(find.text('There is no result to show'), findsOneWidget);
    await openPage(tester, const NoChangePage(), argument: 'erased');
    await openPage(tester, const TestResultPage(), argument: 'erased');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the ways there have a name', (tester) async {
    setPhone(tester);
    await startApp(tester, services: await openProgress(tester));
    final page = tester.element(find.byType(Scaffold).first);
    AppRoute.noChange.open<void>(page, argument: _bench).ignore();
    await lookAt(tester);
    // In no plan: the user has to think of it.
    expect(find.textContaining('in none of your plans'), findsOneWidget);
  });
}
