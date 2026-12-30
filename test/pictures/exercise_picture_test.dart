// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/pictures/body_key.dart';
import 'package:jolokilo/pictures/body_picture.dart';
import 'package:jolokilo/pictures/exercise_picture.dart';
import 'package:jolokilo/pictures/movements.g.dart';
import 'package:jolokilo/pictures/muscle.dart';
import 'package:jolokilo/pictures/picture_colours.dart';
import 'package:material_ui/material_ui.dart';

import 'examples.dart';

void main() {
  test('every movement is drawn for a known exercise, in two steps unless '
      'it is held', () {
    final list = File('assets/exercises/exercises.json').readAsStringSync();
    final exercises = (jsonDecode(list) as Map)['exercises'] as List;
    expect(
      movements.keys,
      movementBatches.values.expand((batch) => batch.keys),
    );
    expect({
      for (final exercise in exercises) (exercise as Map)['key'],
    }, containsAll(movements.keys));
    for (final MapEntry(key: exercise, value: steps) in movements.entries) {
      expect(steps, hasLength(exercise == 'plank' ? 1 : 2), reason: exercise);
    }
    expect(ExercisePicture.hasMovement('squat'), isTrue);
    expect(ExercisePicture.hasMovement(null), isFalse);
  });

  for (final brightness in Brightness.values) {
    for (final exercise in movements.keys) {
      testWidgets('$exercise lies on a light card, ${brightness.name}', (
        tester,
      ) async {
        await tester.pumpWidget(
          page(
            theme: ThemeData(brightness: brightness),
            ExercisePicture(exercise: exercise, name: 'Name', muscles: squat),
          ),
        );
        final card = tester.widget<Container>(find.byType(Container));
        final decoration = card.decoration! as BoxDecoration;
        expect(decoration.color, PictureColours.card);
        expect(find.byType(BodyPicture), findsNothing);
        expect(
          find.bySemanticsLabel(
            exercise == 'plank'
                ? 'Name: the position to hold'
                : 'Name: the movement in two steps',
          ),
          findsOneWidget,
        );
      });
    }
  }

  testWidgets('a held position is as large as one step, in the middle', (
    tester,
  ) async {
    Future<(Size, Rect)> sizes(String exercise) async {
      await tester.pumpWidget(
        page(ExercisePicture(exercise: exercise, name: '', muscles: squat)),
      );
      final card = find.byType(ExercisePicture);
      final step = find.descendant(
        of: card,
        matching: find.byType(AspectRatio),
      );
      return (tester.getSize(card), tester.getRect(step.first));
    }

    final (card, step) = await sizes('squat');
    final (heldCard, held) = await sizes('plank');
    expect(heldCard, card);
    expect(held.size, step.size);
    expect(held.center.dx, tester.getCenter(find.byType(ExercisePicture)).dx);
  });

  for (final (what, exercise, muscles) in [
    ('without a drawing', 'not_drawn_yet', push),
    ('of the user', null, push),
    ('of the user without muscles', null, <Muscle, MuscleMark>{}),
  ]) {
    testWidgets('an exercise $what shows the body', (tester) async {
      await tester.pumpWidget(
        page(
          ExercisePicture(exercise: exercise, name: 'Name', muscles: muscles),
        ),
      );
      final body = tester.widget<BodyPicture>(find.byType(BodyPicture));
      expect(body.marks, muscles);
      expect(tester.getSize(find.byType(BodyPicture)).width, 250);
      expect(find.byType(BodyKey), findsOneWidget);
    });
  }

  testWidgets('without a set of colours the pictures follow the theme', (
    tester,
  ) async {
    for (final (brightness, colours) in [
      (Brightness.light, PictureColours.light),
      (Brightness.dark, PictureColours.dark),
    ]) {
      late PictureColours found;
      await tester.pumpWidget(
        Theme(
          data: ThemeData(brightness: brightness),
          child: Builder(
            builder: (context) {
              found = PictureColours.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(found, colours);
    }
  });
}
