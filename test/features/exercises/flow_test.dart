// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/exercises/exercise_warning.dart';
import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/exercises/muscle_choice.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/features/exercises/own_exercise_page.dart';
import 'package:jolokilo/features/exercises/pick_exercise_page.dart';
import 'package:jolokilo/pictures/body_picture.dart';
import 'package:jolokilo/pictures/exercise_picture.dart';
import 'package:jolokilo/pictures/muscle.dart';
import 'package:jolokilo/pictures/trained_marks.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import '../../support/slow_database.dart';
import 'samples.dart';

void main() {
  late AppServices services;

  Future<BuildContext> start(
    WidgetTester tester, {
    String language = 'en',
  }) async {
    setPhone(tester, language: language);
    services = await openServices(tester, fill: addOwn);
    await startApp(tester, services: services);
    return tester.element(find.byType(Scaffold).first);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await lookAt(tester);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(EditableText).last, text);
    await tester.pumpAndSettle();
  }

  List<String> rows(WidgetTester tester) => [
    for (final row in tester.widgetList<AppRow>(find.byType(AppRow))) row.title,
  ];

  Map<Muscle, MuscleMark> marks(WidgetTester tester) =>
      tester.widget<BodyPicture>(find.byType(BodyPicture).last).marks;

  Future<void> tapMuscle(WidgetTester tester, Muscle muscle) async {
    tester.widget<BodyPicture>(find.byType(BodyPicture).last).onMuscleTap!(
      muscle,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('one exercise: search, look at it, take it', (tester) async {
    final context = await start(tester, language: 'de');
    KnownExercise? answer;
    pickExercise(
      context,
      title: 'Andere Übung',
    ).then((it) => answer = it).ignore();
    await tester.pumpAndSettle();
    expect(find.text('Andere Übung'), findsOneWidget);

    await type(tester, 'kniebeuge');
    expect(rows(tester).first, 'Kniebeuge');
    await tap(tester, 'Kniebeuge');
    await tap(tester, 'Diese Übung nehmen');

    expect(find.byType(PickExercisePage), findsNothing);
    expect(answer!.id, 'squat');
    expect(answer!.kind, ExerciseKind.weightAndReps);
    expect(answer!.muscles[TrainedMuscle.glutes], MuscleRole.main);
  });

  testWidgets('one exercise: going back gives none', (tester) async {
    final context = await start(tester);
    var isOver = false;
    KnownExercise? answer;
    pickExercise(context).then((it) => (isOver, answer) = (true, it)).ignore();
    await tester.pumpAndSettle();
    await tap(tester, 'Squat');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(isOver, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect((isOver, answer), (true, null));
  });

  testWidgets('several exercises come in the order they were chosen, one can '
      'be left out again, and going back loses none', (tester) async {
    for (final goBack in [false, true]) {
      final context = await start(tester);
      List<KnownExercise>? answer;
      pickExercises(context).then((it) => answer = it).ignore();
      await tester.pumpAndSettle();
      for (final name in ['Lunge', 'Squat', 'Leg press']) {
        await tap(tester, name);
        await tap(tester, 'Take this exercise');
      }
      expect(find.text('Done, 3 exercises chosen'), findsOneWidget);
      await tap(tester, 'Squat');
      await tap(tester, 'Don’t take it after all');
      expect(answer, isNull);

      if (goBack) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      } else {
        await tap(tester, 'Done, 2 exercises chosen');
      }
      expect(answer!.map((it) => it.id), ['lunge', 'leg_press']);
    }
  });

  testWidgets('an exercise that is missing is made with the typed name and is '
      'chosen at once', (tester) async {
    final context = await start(tester);
    KnownExercise? answer;
    pickExercise(context).then((it) => answer = it).ignore();
    await tester.pumpAndSettle();
    await type(tester, 'Xylophone');
    expect(find.text('Nothing found'), findsOneWidget);
    await tap(tester, 'My exercise is missing');
    expect(find.text('Xylophone'), findsOneWidget);

    await tap(tester, 'Save exercise');
    expect(find.textContaining('trains most'), findsOneWidget);
    await tapMuscle(tester, Muscle.lats);
    expect(find.textContaining('trains most'), findsNothing);
    await tap(tester, 'Seconds');
    await tap(tester, 'Save exercise');

    expect(answer!.nameIn('pl'), 'Xylophone');
    expect((answer!.isOwn, answer!.kind), (true, ExerciseKind.seconds));
    expect(answer!.muscles, {TrainedMuscle.lats: MuscleRole.main});
  });

  testWidgets('the first exercise offered is an own one, marked as such, then '
      'the basic movements', (tester) async {
    final context = await start(tester);
    pickExercise(context).ignore();
    await tester.pumpAndSettle();
    expect(rows(tester).take(3), ['Garage press', 'Squat', 'Leg press']);
    expect(find.text('my own'), findsOneWidget);
  });

  testWidgets('every muscle has a filter, and it finds something', (
    tester,
  ) async {
    final context = await start(tester);
    pickExercise(context).ignore();
    await tester.pumpAndSettle();
    final groups = BodyPartGroup.values.length;
    final chips = find.byType(AppChip);
    expect(chips, findsNWidgets(groups));
    for (final (index, group) in BodyPartGroup.values.indexed) {
      await tester.tap(chips.at(index));
      await tester.pumpAndSettle();
      expect(rows(tester), isNotEmpty, reason: '$group');
      if (group.muscles.length == 1) continue;
      expect(chips, findsNWidgets(groups + group.muscles.length));
      for (var i = 0; i < group.muscles.length; i++) {
        await tester.tap(chips.at(groups + i));
        await tester.pumpAndSettle();
        expect(rows(tester), isNotEmpty, reason: '${group.muscles[i]}');
      }
    }
  });

  testWidgets('filter and search work together, and the filter can be taken '
      'away', (tester) async {
    final context = await start(tester);
    pickExercise(context).ignore();
    await tester.pumpAndSettle();
    await tap(tester, 'Arms');
    await type(tester, 'squat');
    expect(find.text('Nothing found'), findsOneWidget);
    await tap(tester, 'Look in all muscles');
    expect(rows(tester).first, 'Squat');
  });

  testWidgets('the search keeps its text and keyboard when the keyboard takes '
      'the room', (tester) async {
    final context = await start(tester);
    pickExercise(context).ignore();
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(EditableText));
    await type(tester, 'dea');
    tester.view.viewInsets = const FakeViewPadding(bottom: 500);
    await tester.pumpAndSettle();
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.widget.focusNode.hasFocus, isTrue);
    expect(field.textEditingValue.text, 'dea');
    expect(rows(tester).first, 'Deadlift');
  });

  testWidgets('only an exercise that has a drawing shows a movement', (
    tester,
  ) async {
    final context = await start(tester);
    for (final (id, isDrawn) in [
      ('squat', true),
      ('bench_press', true),
      ('front_barbell_squat', true),
      ('wide_stance_barbell_squat', true),
      ('olympic_squat', false),
      ('row', true),
      ('plank', true),
      (ownId, false),
    ]) {
      AppRoute.exercise.open<void>(context, argument: id).ignore();
      await tester.pumpAndSettle();
      expect(find.byType(BodyPicture), findsOneWidget, reason: id);
      expect(
        find.byType(ExercisePicture),
        isDrawn ? findsOneWidget : findsNothing,
        reason: id,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('without a workout there are no results, with one they appear '
      'while the page is open', (tester) async {
    final context = await start(tester);
    AppRoute.exercise.open<void>(context, argument: 'plank').ignore();
    await tester.pumpAndSettle();
    expect(find.text('My results so far'), findsNothing);
    await tester.runAsync(
      () => services.database.write(
        (writer) => addWorkout(writer, '2025-12-24', 'plank', [
          set(null, null, seconds: 45),
        ], kind: ExerciseKind.seconds),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('My results so far'), findsOneWidget);
    expect(
      find.text('Best: 45 seconds\nLast time, 24 Dec 2025: 45 seconds'),
      findsOneWidget,
    );
  });

  testWidgets('tapping a muscle goes main, helping, light, off', (
    tester,
  ) async {
    final context = await start(tester);
    AppRoute.ownExercise
        .open<String>(context, argument: const NewOwnExercise())
        .ignore();
    await tester.pumpAndSettle();
    for (final mark in [
      MuscleMark.main,
      MuscleMark.helping,
      MuscleMark.light,
      null,
      MuscleMark.main,
    ]) {
      await tapMuscle(tester, Muscle.chest);
      expect(marks(tester), mark == null ? isEmpty : {Muscle.chest: mark});
    }
  });

  testWidgets('without a name nothing is saved, and the message says so', (
    tester,
  ) async {
    final context = await start(tester);
    AppRoute.ownExercise.open<String>(context).ignore();
    await tester.pumpAndSettle();
    await type(tester, '   ');
    await tapMuscle(tester, Muscle.chest);
    await tap(tester, 'Save exercise');
    expect(find.text('Give the exercise a name.'), findsOneWidget);
    expect(find.byType(OwnExercisePage), findsOneWidget);
  });

  testWidgets('an own exercise is changed; a name that exists is allowed after '
      'a hint', (tester) async {
    final context = await start(tester);
    AppRoute.exercise.open<void>(context, argument: ownId).ignore();
    await tester.pumpAndSettle();
    await tap(tester, 'Change exercise');
    await type(tester, 'hip-thrust ');
    await tap(tester, 'Reps');

    await tap(tester, 'Save exercise');
    await tap(tester, 'Change the name');
    expect(find.byType(OwnExercisePage), findsOneWidget);
    await tap(tester, 'Save exercise');
    await tap(tester, 'Save anyway');
    expect(find.byType(OwnExercisePage), findsNothing);
    // The page below shows it at once.
    expect(find.text('hip-thrust'), findsOneWidget);

    final stored = (await services.database.read.one(Exercises.table, ownId))!;
    expect((stored.ownName, stored.kind), ('hip-thrust', ExerciseKind.reps));
  });

  testWidgets('its own old name is no double', (tester) async {
    final context = await start(tester);
    AppRoute.ownExercise.open<String>(context, argument: ownId).ignore();
    await tester.pumpAndSettle();
    await tap(tester, 'Save exercise');
    expect(find.byType(OwnExercisePage), findsNothing);
  });

  testWidgets('once sets were logged, the kind can no longer be changed', (
    tester,
  ) async {
    final context = await start(tester);
    await tester.runAsync(
      () => services.database.write(
        (writer) => addWorkout(writer, '2025-12-24', ownId, [set(40000, 8)]),
      ),
    );
    AppRoute.ownExercise.open<String>(context, argument: ownId).ignore();
    await tester.pumpAndSettle();
    expect(find.text('Seconds'), findsNothing);
    expect(find.textContaining('This stays as it is'), findsOneWidget);
    expect(tester.widget<AppChip>(find.byType(AppChip)).onTap, isNull);
  });

  testWidgets("the app's exercises can't be changed", (tester) async {
    final context = await start(tester);
    AppRoute.exercise.open<void>(context, argument: 'squat').ignore();
    await tester.pumpAndSettle();
    expect(find.text('Change exercise'), findsNothing);
  });

  testWidgets('only checked exercises have a mark, and one line above the list '
      'says so', (tester) async {
    final context = await start(tester);
    final list = await services.exerciseList;
    final all = (await tester.runAsync(
      () => services.database.knownExercises(list),
    ))!;
    pickExercise(context).ignore();
    await tester.pumpAndSettle();
    for (final state in CheckState.values) {
      final exercise = all.lastWhere((it) => it.checkState == state);
      await type(tester, exercise.nameIn('en'));
      expect(rows(tester).first, exercise.nameIn('en'));
      expect(
        find.descendant(
          of: find.byType(AppRow).first,
          matching: find.text('checked'),
        ),
        state == CheckState.checked ? findsOneWidget : findsNothing,
        reason: state.name,
      );
      expect(find.textContaining('The others are not checked'), findsOneWidget);
    }
  });

  testWidgets('a long name from the search keeps to the limit of the field', (
    tester,
  ) async {
    final context = await start(tester);
    KnownExercise? answer;
    pickExercise(context).then((it) => answer = it).ignore();
    await tester.pumpAndSettle();
    await type(tester, '🏋' * 200);
    await tap(tester, 'My exercise is missing');
    await tapMuscle(tester, Muscle.lats);
    await tap(tester, 'Save exercise');
    expect(answer!.nameIn('en'), '🏋' * 60);
  });

  testWidgets('"Save exercise", then back before it is stored: stored once', (
    tester,
  ) async {
    setPhone(tester);
    final slow = SlowFactory(databaseFactoryFfiNoIsolate);
    services = await openServices(tester, fill: addOwn, factory: slow);
    await startApp(tester, services: services);
    String? answer;
    AppRoute.ownExercise
        .open<String>(
          tester.element(find.byType(Scaffold).first),
          argument: const NewOwnExercise(name: 'Xylophone'),
        )
        .then((it) => answer = it)
        .ignore();
    await tester.pumpAndSettle();
    await tapMuscle(tester, Muscle.chest);
    await lookAt(tester);
    slow.pause = const Duration(milliseconds: 300);
    await tester.tap(find.text('Save exercise'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.binding.handlePopRoute();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Leave without saving?'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(OwnExercisePage), findsNothing);
    expect(answer, isNotNull);
  });

  testWidgets('leaving asks only if something was entered', (tester) async {
    final context = await start(tester);
    void open(Object argument) =>
        AppRoute.ownExercise.open<String>(context, argument: argument).ignore();
    Future<void> goBack() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    final page = find.byType(OwnExercisePage);
    for (final argument in [
      const NewOwnExercise(),
      const NewOwnExercise(name: 'Xylophone'),
      ownId,
    ]) {
      open(argument);
      await tester.pumpAndSettle();
      await goBack();
      expect(page, findsNothing, reason: '$argument');
    }

    for (final enter in [
      () => type(tester, 'Something'),
      () => tapMuscle(tester, Muscle.chest),
    ]) {
      open(const NewOwnExercise());
      await tester.pumpAndSettle();
      await enter();
      await goBack();
      expect(find.text('Leave without saving?'), findsOneWidget);
      await tap(tester, 'Keep editing');
      expect(page, findsOneWidget);
      await lookAt(tester);
      await tester.tap(find.byTooltip('Back').last);
      await tester.pumpAndSettle();
      await tap(tester, 'Don’t save');
      expect(page, findsNothing);
    }
  });

  group('the bar comes down to the throat:', () {
    final warnings = {
      'en':
          'The bar comes down to your throat here. Set the safety bars just '
          'above your throat, or have a spotter.',
      'de':
          'Hier kommt die Stange bis zum Hals herunter. Stell die '
          'Sicherheitsstangen knapp über Halshöhe ein oder lass dich von '
          'jemandem sichern.',
      'pl':
          'Sztanga schodzi tu aż do gardła. Ustaw belki asekuracyjne tuż nad '
          'wysokością gardła albo ćwicz z kimś, kto cię asekuruje.',
    };

    testWidgets('every exercise with a warning is in the list and shows it, '
        'others do not', (tester) async {
      final context = await start(tester);
      final list = await services.exerciseList;
      final ids = ExerciseWarning.barToThroat.exercises;
      expect(ids, {'barbell_guillotine_bench_press', 'neck_press'});
      expect(list.byKey.keys, containsAll(ids));
      for (final id in [...ids, 'bench_press', ownId]) {
        AppRoute.exercise.open<void>(context, argument: id).ignore();
        await tester.pumpAndSettle();
        expect(
          find.text(warnings['en']!),
          ids.contains(id) ? findsOneWidget : findsNothing,
          reason: id,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('whoever picks the exercise sees it before taking it, and it '
        'is read aloud before the pictures', (tester) async {
      final reader = tester.ensureSemantics();
      final context = await start(tester);
      pickExercise(context).ignore();
      await tester.pumpAndSettle();
      await type(tester, 'neck press');
      await tap(tester, 'Neck Press');
      expect(find.text('Take this exercise').hitTestable(), findsOneWidget);
      expect(find.text(warnings['en']!).hitTestable(), findsOneWidget);
      final spoken = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      final at = spoken.indexOf(warnings['en']!);
      expect(at, isNonNegative);
      expect(
        at,
        lessThan(
          spoken.indexWhere((it) => it.startsWith('Body from the front')),
        ),
      );
      reader.dispose();
    });

    for (final MapEntry(key: language, value: text) in warnings.entries) {
      testWidgets('fits the smallest phone with the largest text, $language', (
        tester,
      ) async {
        setPhone(
          tester,
          size: const Size(320, 568),
          language: language,
          textScale: 2,
        );
        services = await openServices(tester);
        await startApp(tester, services: services);
        AppRoute.exercise
            .open<void>(
              tester.element(find.byType(Scaffold).first),
              argument: 'neck_press',
            )
            .ignore();
        await tester.pumpAndSettle();
        await lookAt(tester);
        expect(find.text(text), findsOneWidget);
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
      });
    }
  });

  test('every area of the picture has its stored muscle', () {
    for (final muscle in Muscle.values) {
      expect(marksOf({trainedMuscleOf(muscle): MuscleRole.main}), {
        muscle: MuscleMark.main,
      });
    }
    expect(marksOf({TrainedMuscle.neck: MuscleRole.main}), isEmpty);
  });
}
