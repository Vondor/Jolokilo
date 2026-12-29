// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/pictures/body_key.dart';
import 'package:jolokilo/pictures/body_picture.dart';
import 'package:jolokilo/pictures/body_shapes.dart';
import 'package:jolokilo/pictures/muscle.dart';

import 'examples.dart';

/// Where each muscle is, chosen by hand and not computed from the drawing's
/// data, so that a wrong name in the data is found: steps to the side of the body's middle line, then
/// down, in the units of the drawing.
const _front = {
  Muscle.upperBack: Offset(28, 157),
  Muscle.frontShoulders: Offset(88, 195),
  Muscle.sideShoulders: Offset(107, 200),
  Muscle.chest: Offset(40, 205),
  Muscle.biceps: Offset(104, 268),
  Muscle.forearms: Offset(128, 340),
  Muscle.abs: Offset(15, 260),
  Muscle.sideAbs: Offset(52, 290),
  Muscle.frontThighs: Offset(70, 520),
  Muscle.innerThighs: Offset(24, 510),
  Muscle.calves: Offset(68, 700),
};
const _back = {
  Muscle.upperBack: Offset(18, 180),
  Muscle.rearShoulders: Offset(95, 200),
  Muscle.lats: Offset(55, 270),
  Muscle.lowerBack: Offset(12, 350),
  Muscle.triceps: Offset(116, 270),
  Muscle.forearms: Offset(128, 340),
  Muscle.glutes: Offset(40, 430),
  Muscle.backThighs: Offset(68, 540),
  Muscle.calves: Offset(38, 700),
};

const _width = 350.0;
const _scale = _width / 720;

/// From the drawing's units to the picture on the screen.
Offset _onScreen(WidgetTester tester, Offset drawing) =>
    tester.getTopLeft(find.byType(BodyPicture)) +
    (drawing - const Offset(10, 25)) * _scale;

void main() {
  test('front and back together show all 17 muscles', () {
    expect({..._front.keys, ..._back.keys}, Muscle.values.toSet());
    expect(Muscle.values, hasLength(17));
    Set<Muscle> drawn(List<MuscleShape> shapes) => {
      for (final shape in shapes) ?shape.muscle,
    };
    expect(drawn(BodyShapes.front), _front.keys.toSet());
    expect(drawn(BodyShapes.back), _back.keys.toSet());
  });

  for (final (view, middle, muscles) in [
    ('front', 190.0, _front),
    ('back', 550.0, _back),
  ]) {
    for (final MapEntry(key: muscle, value: place) in muscles.entries) {
      testWidgets('a tap on ${muscle.name}, $view, left and right', (
        tester,
      ) async {
        final taps = <Muscle>[];
        await tester.pumpWidget(
          page(BodyPicture(marks: balance, onMuscleTap: taps.add)),
        );
        for (final side in [-1, 1]) {
          await tester.tapAt(
            _onScreen(tester, Offset(middle + side * place.dx, place.dy)),
          );
        }
        expect(taps, [muscle, muscle]);
      });
    }
  }

  testWidgets('the shoulder blades belong to the upper back', (tester) async {
    final taps = <Muscle>[];
    await tester.pumpWidget(
      page(BodyPicture(marks: balance, onMuscleTap: taps.add)),
    );
    for (final side in [-1, 1]) {
      await tester.tapAt(_onScreen(tester, Offset(550.0 + side * 65, 200)));
    }
    expect(taps, [Muscle.upperBack, Muscle.upperBack]);
  });

  testWidgets('a tap just beside a muscle still finds it, one far away or on '
      'the shin does nothing', (tester) async {
    final taps = <Muscle>[];
    await tester.pumpWidget(
      page(BodyPicture(marks: const {}, onMuscleTap: taps.add)),
    );
    const forearm = Offset(190 + 128, 340);
    await tester.tapAt(_onScreen(tester, forearm) + const Offset(18, 0));
    expect(taps, [Muscle.forearms]);
    await tester.tapAt(_onScreen(tester, const Offset(190, 60)));
    await tester.tapAt(_onScreen(tester, const Offset(190 + 50, 720)));
    expect(taps, hasLength(1));
  });

  testWidgets('the picture is as wide as its place and keeps its shape', (
    tester,
  ) async {
    await tester.pumpWidget(page(width: 204, const BodyPicture(marks: push)));
    final size = tester.getSize(find.byType(BodyPicture));
    expect(size.width, 204);
    expect(size.height, closeTo(204 * 850 / 720, 0.01));
  });

  group('read aloud', () {
    for (final (language, sentence) in [
      (
        'en',
        'Body from the front and the back. Main: Front shoulders, Side '
            'shoulders, Chest, Triceps. Helping: Upper back.',
      ),
      (
        'de',
        'Körper von vorn und hinten. Hauptmuskel: Schulter vorn, Schulter '
            'seitlich, Brust, Trizeps. Hilft mit: Oberer Rücken.',
      ),
      (
        'pl',
        'Ciało z przodu i z tyłu. Główny: Przód barków, Bok barków, Klatka '
            'piersiowa, Triceps. Pomaga: Górna część pleców.',
      ),
    ]) {
      testWidgets('the muscles by name, $language', (tester) async {
        await tester.pumpWidget(
          page(const BodyPicture(marks: push), locale: Locale(language)),
        );
        expect(
          tester.getSemantics(find.byType(BodyPicture)),
          isSemantics(label: sentence, isImage: true),
        );
      });
    }

    testWidgets('a body without marks says so', (tester) async {
      await tester.pumpWidget(page(const BodyPicture(marks: {})));
      expect(
        find.bySemanticsLabel(RegExp('No muscle is marked')),
        findsOneWidget,
      );
    });

    testWidgets('each muscle is a button if it can be tapped', (tester) async {
      final taps = <Muscle>[];
      await tester.pumpWidget(
        page(BodyPicture(marks: balance, onMuscleTap: taps.add)),
      );
      final buttons = find.semantics.byPredicate(
        (node) => node.flagsCollection.isButton,
      );
      expect(buttons, findsNWidgets(_front.length + _back.length));
      tester.semantics.tap(find.semantics.byLabel('Side abs, Not trained'));
      expect(taps, [Muscle.sideAbs]);
    });

    testWidgets('without a tap there are no buttons', (tester) async {
      await tester.pumpWidget(page(const BodyPicture(marks: push)));
      expect(find.semantics.byLabel('Chest, Main'), findsNothing);
    });
  });

  for (final (language, words) in [
    (
      'en',
      [
        'Main',
        'Helping',
        'Light',
        'Not trained',
        'A little',
        'Enough',
        'A lot',
      ],
    ),
    (
      'de',
      [
        'Hauptmuskel',
        'Hilft mit',
        'Leicht',
        'Nicht trainiert',
        'Wenig',
        'Genug',
        'Viel',
      ],
    ),
    (
      'pl',
      [
        'Główny',
        'Pomaga',
        'Lekko',
        'Nietrenowane',
        'Mało',
        'Wystarczy',
        'Dużo',
      ],
    ),
  ]) {
    testWidgets('both keys name their colours, $language', (tester) async {
      await tester.pumpWidget(
        page(
          locale: Locale(language),
          const Column(
            children: [
              BodyKey(marks: MuscleMark.usedKey),
              BodyKey(marks: MuscleMark.trainedKey),
            ],
          ),
        ),
      );
      final shown = [
        for (final text in tester.widgetList<Text>(find.byType(Text)))
          text.data,
      ];
      expect(shown, words);
    });
  }

  testWidgets('the key still fits with very large text', (tester) async {
    await tester.pumpWidget(
      page(
        locale: const Locale('de'),
        width: 280,
        MediaQuery.withClampedTextScaling(
          minScaleFactor: 3,
          child: const SingleChildScrollView(
            child: BodyKey(marks: MuscleMark.values),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
