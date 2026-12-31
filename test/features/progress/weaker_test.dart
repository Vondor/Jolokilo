// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/plans/plan_exercise_page.dart';
import 'package:jolokilo/features/progress/exercise_progress_page.dart';
import 'package:jolokilo/features/progress/getting_weaker_page.dart';
import 'package:jolokilo/features/progress/pain_page.dart';
import 'package:jolokilo/features/settings/settings_page.dart';
import 'package:jolokilo/features/workout/workout_done_page.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import 'samples.dart';
import 'try_samples.dart';

const _rdl = 'romanian_deadlift';

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).hitTestable().last);
  await lookAt(tester);
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await lookAt(tester);
}

Future<AppServices> _start(
  WidgetTester tester, {
  List<String> plans = const ['Pull'],
  String language = 'en',
}) async {
  setPhone(tester, language: language);
  final services = await openProgress(
    tester,
    fill: (Writer writer) async {
      await train(writer, _rdl, falling);
      for (final it in plans) {
        await addPlan(writer, it, exercise: _rdl);
      }
    },
  );
  await startApp(tester, services: services);
  return services;
}

Future<List<String?>> _answers(AppServices services) async => [
  for (final it in await services.database.read.all(ProgressAnswers.table))
    it.answer,
];

Future<List<PlanExercise>> _places(AppServices services) =>
    services.database.read.all(PlanExercises.table);

void main() {
  testWidgets('from the workout to an answer, and "Undo"', (tester) async {
    final services = await _start(tester);
    await openPage(tester, const WorkoutDonePage(), argument: '$_rdl.13');
    expect(find.textContaining('is going down'), findsOneWidget);
    await _tap(tester, 'Answer');
    expect(find.text('You’re getting weaker here'), findsOneWidget);
    expect(find.textContaining('can’t know why'), findsOneWidget);
    await _tap(tester, 'I was ill or had a break');
    expect(find.byType(GettingWeakerPage), findsNothing);
    expect(await _answers(services), ['ill_or_break']);
    await tester.tap(find.text('Undo'));
    await lookAt(tester);
    expect(await _answers(services), isEmpty);
    expect((await _places(services)).single.target.weightGrams, 80000);
  });

  testWidgets('"Not now" asks again next week', (tester) async {
    final services = await _start(tester);
    await openPage(tester, const GettingWeakerPage(), argument: _rdl);
    await _tap(tester, 'Not now');
    expect(find.byType(GettingWeakerPage), findsNothing);
    final it = (await services.database.read.all(ProgressAnswers.table)).single;
    expect((it.answer, it.askAgainDay), (null, '2027-01-05'));
  });

  testWidgets('back without a part: nothing is stored', (tester) async {
    final services = await _start(tester);
    await openPage(tester, const GettingWeakerPage(), argument: _rdl);
    await _tap(tester, 'Something hurts');
    expect(find.text('Keep it, with less weight'), findsNothing);
    await _back(tester);
    expect(find.text('Do you know why?'), findsOneWidget);
    expect(await _answers(services), isEmpty);
    // And it can be opened again.
    await _tap(tester, 'Something hurts');
    expect(find.byType(PainPage), findsOneWidget);
  });

  testWidgets('it hurts: less weight, chosen by the user', (tester) async {
    final services = await _start(tester);
    await openPage(tester, const ExerciseProgressPage(), argument: _rdl);
    await _tap(tester, 'Do you know why?');
    await _tap(tester, 'Something hurts');
    await _tap(tester, 'Lower back');
    expect(find.text('We’ll be careful with your lower back'), findsOneWidget);
    expect(find.text('Romanian deadlift'), findsOneWidget);
    await _tap(tester, 'Keep it, with less weight');
    expect(find.byType(PlanExercisePage), findsOneWidget);
    expect((await _places(services)).single.target.weightGrams, 80000);
    await _back(tester);
    expect(find.byType(PainPage), findsNothing);
    expect(find.byType(GettingWeakerPage), findsNothing);
    expect(find.text('The app is careful here'), findsOneWidget);
    expect(find.text('Do you know why?'), findsNothing);
    // It can be changed from there.
    await _tap(tester, 'Change');
    await _tap(tester, 'Lower back');
    await _back(tester);
    expect(find.text('Do you know why?'), findsOneWidget);
    expect(await _answers(services), isEmpty);
  });

  testWidgets('in several plans: in which one', (tester) async {
    await _start(tester, plans: ['Pull', 'Legs']);
    await openPage(tester, const GettingWeakerPage(), argument: _rdl);
    await _tap(tester, 'Something hurts');
    await _tap(tester, 'Hip');
    await _tap(tester, 'Keep it, with less weight');
    expect(find.text('In which plan do you want less weight?'), findsOneWidget);
    await _tap(tester, 'Legs');
    expect(find.byType(PlanExercisePage), findsOneWidget);
  });

  testWidgets('another exercise, only after a yes', (tester) async {
    final services = await _start(tester);
    await openPage(tester, const GettingWeakerPage(), argument: _rdl);
    await _tap(tester, 'Something hurts');
    await _tap(tester, 'Lower back');
    Future<void> choose() async {
      await _tap(tester, 'Show other exercises');
      await tester.enterText(find.byType(EditableText), 'leg curl');
      await lookAt(tester);
      await _tap(tester, 'Leg curl');
      await _tap(tester, 'Take this exercise');
    }

    await choose();
    expect(find.text('Swap the exercise?'), findsOneWidget);
    expect(find.textContaining('in: Pull'), findsOneWidget);
    await _tap(tester, 'Cancel');
    expect((await _places(services)).single.exerciseId, _rdl);
    await choose();
    await _tap(tester, 'Swap');
    expect((await _places(services)).single.exerciseId, 'leg_curl');
    expect(find.byType(PainPage), findsNothing);
    expect(find.byType(GettingWeakerPage), findsNothing);
    await tester.tap(find.text('Undo'));
    await lookAt(tester);
    expect((await _places(services)).single.exerciseId, _rdl);
  });

  for (final (language, leg, sentence) in const [
    (
      'en',
      'Leg curl',
      '“Leg curl” instead of “Romanian deadlift”, in: Pull. '
          'Sets and rest stay. You enter the weight yourself.',
    ),
    (
      'de',
      'Beinbeuger',
      '„Beinbeuger“ statt „Rumänisches Kreuzheben“, in: Pull. '
          'Sätze und Pause bleiben. Das Gewicht trägst du selbst ein.',
    ),
    (
      'pl',
      'Uginanie nóg',
      '„Uginanie nóg” zamiast „Rumuński martwy ciąg”, w: Pull. '
          'Serie i przerwa zostają. Ciężar wpisujesz samodzielnie.',
    ),
  ]) {
    testWidgets('the new exercise takes the place of the hurting one: '
        '$language', (tester) async {
      final texts = lookupAppLocalizations(Locale(language));
      await _start(tester, language: language);
      await openPage(tester, const GettingWeakerPage(), argument: _rdl);
      await _tap(tester, texts.weakerPain);
      await _tap(tester, texts.painRegion('lowerBack'));
      await _tap(tester, texts.painOthers);
      await tester.enterText(find.byType(EditableText), leg);
      await lookAt(tester);
      await _tap(tester, leg);
      await _tap(tester, texts.exercisesTake);
      expect(find.text(sentence), findsOneWidget);
    });
  }

  testWidgets('without a plan nothing pretends to change', (tester) async {
    await _start(tester, plans: const []);
    await openPage(tester, const GettingWeakerPage(), argument: _rdl);
    await _tap(tester, 'Something hurts');
    await _tap(tester, 'Other');
    expect(find.textContaining('for any exercise'), findsOneWidget);
    await _tap(tester, 'Keep it, with less weight');
    expect(find.textContaining('in none of your plans'), findsOneWidget);
  });

  testWidgets('the settings show it and lead to it', (tester) async {
    final services = await _start(tester);
    await openPage(tester, const SettingsPage());
    expect(find.text('If something hurts, say where'), findsOneWidget);
    await _tap(tester, 'Careful with');
    await _tap(tester, 'Knee');
    // Nothing was said about an exercise.
    expect(find.text('Show other exercises'), findsNothing);
    expect(await _answers(services), isEmpty);
    await _back(tester);
    expect(find.text('Knee'), findsOneWidget);
  });
}
