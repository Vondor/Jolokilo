// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/pictures/body_key.dart';
import 'package:jolokilo/pictures/body_picture.dart';
import 'package:jolokilo/pictures/exercise_picture.dart';
import 'package:jolokilo/pictures/muscle.dart';
import 'package:jolokilo/pictures/picture_colours.dart';
import 'package:material_ui/material_ui.dart';

import 'examples.dart';

/// Every picture as an image, so that a change to a drawing is seen. After a
/// wanted change, look at the new images and run
/// `flutter test --update-goldens test/pictures/looks_test.dart`.
void main() {
  setUpAll(() async {
    final flutter = Platform.environment['FLUTTER_ROOT']!;
    final fonts = '$flutter/bin/cache/artifacts/material_fonts';
    final loader = FontLoader('Roboto');
    for (final weight in ['Medium', 'Bold']) {
      loader.addFont(
        File('$fonts/Roboto-$weight.ttf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    }
    await loader.load();
  });

  for (final (name, brightness, colours) in [
    ('light', Brightness.light, PictureColours.light),
    ('dark', Brightness.dark, PictureColours.dark),
  ]) {
    final theme = ThemeData(
      brightness: brightness,
      scaffoldBackgroundColor: colours.background,
    );

    Future<void> compare(
      WidgetTester tester,
      String picture,
      List<Widget> parts,
      Size size,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        page(
          theme: theme,
          Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: parts),
        ),
      );
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/${picture}_$name.png'),
      );
    }

    testWidgets('muscles used, $name', (tester) async {
      await compare(tester, 'used', const [
        BodyPicture(marks: squat),
        BodyKey(marks: MuscleMark.usedKey),
      ], const Size(390, 480));
    });

    testWidgets('muscles trained, $name', (tester) async {
      await compare(tester, 'trained', [
        BodyPicture(marks: balance),
        const BodyKey(marks: MuscleMark.trainedKey),
        const BodyKey(marks: [MuscleMark.maybeTooMuch]),
      ], const Size(390, 510));
    });

    testWidgets('movements, $name', (tester) async {
      await compare(tester, 'movements', const [
        ExercisePicture(
          exercise: 'bench_press',
          name: 'Bench press',
          muscles: push,
        ),
        ExercisePicture(exercise: 'squat', name: 'Squat', muscles: squat),
      ], const Size(390, 380));
    });

    testWidgets('movements of the first batch, $name', (tester) async {
      await compare(tester, 'movements_1', [
        for (final exercise in const [
          'leg_press',
          'lunge',
          'deadlift',
          'romanian_deadlift',
          'hip_thrust',
          'leg_curl',
          'leg_extension',
          'calf_raise',
          'row',
          'overhead_press',
        ])
          ExercisePicture(exercise: exercise, name: exercise, muscles: squat),
      ], const Size(390, 1900));
    });
  }
}
