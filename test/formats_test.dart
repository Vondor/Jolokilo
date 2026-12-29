// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jolokilo/l10n/formats.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/widgets/number_kind.dart';

void main() {
  setUpAll(initializeDateFormatting);

  test('weights follow the language and are never rounded', () {
    for (final (grams, point) in [
      (82500, '82.5'),
      (1250, '1.25'),
      (500, '0.5'),
      (80000, '80'),
      (1, '0.001'),
      (0, '0'),
      (1234567, '1234.567'),
    ]) {
      expect(const Formats('en').decimal(grams, decimals: 3), point);
      for (final language in ['de', 'pl']) {
        expect(
          Formats(language).decimal(grams, decimals: 3),
          point.replaceAll('.', ','),
        );
      }
    }
  });

  test('dates follow the language', () {
    final day = DateTime(2026, 12, 24);
    expect(const Formats('en').day(day), '24 Dec');
    expect(const Formats('de').day(day), '24. Dez.');
    expect(const Formats('pl').day(day), '24 gru');
    expect(const Formats('en').dayAndYear(day), '24 Dec 2026');
    expect(const Formats('de').dayAndYear(day), '24. Dez. 2026');
    expect(const Formats('pl').dayAndYear(day), '24 gru 2026');
  });

  test('Polish has its own form for 1, for 2 and for 5', () {
    final texts = lookupAppLocalizations(const Locale('pl'));
    expect(
      [
        for (final n in [0, 1, 2, 5, 12, 21, 22]) texts.commonSets(n),
      ],
      [
        '0 serii', '1 seria', '2 serie', '5 serii', //
        '12 serii', '21 serii', '22 serie',
      ],
    );
    expect(
      [
        for (final n in [1, 2, 5]) texts.commonExercises(n),
      ],
      ['1 ćwiczenie', '2 ćwiczenia', '5 ćwiczeń'],
    );
    expect(
      [
        for (final n in [1, 2, 5]) texts.commonPlans(n),
      ],
      ['1 plan', '2 plany', '5 planów'],
    );
  });

  test('reads a comma and a point, and nothing below zero', () {
    const kilos = NumberKind.decimal(3);
    for (final (text, grams) in [
      ('82,5', 82500),
      ('82.5', 82500),
      ('82,', 82000),
      ('082', 82000),
      (',5', 500),
      ('1,250', 1250),
      ('1,2500', 1250),
      ('0', 0),
      ('', null),
      (',', null),
      ('-5', null),
      ('1,2.5', null),
      ('1,2505', null),
      ('x', null),
    ]) {
      expect(kilos.parse(text), grams, reason: '"$text"');
    }
  });

  test('whole numbers have no comma', () {
    const reps = NumberKind.whole();
    expect(reps.parse('12'), 12);
    expect(reps.parse('12,5'), isNull);
    expect(reps.parse('-1'), isNull);
  });

  test('reads minutes and seconds', () {
    const rest = NumberKind.clock();
    for (final (text, seconds) in [
      ('0', 0),
      ('2', 120),
      ('9', 540),
      ('10', 10),
      ('90', 90),
      ('150', 150),
      ('2:', 120),
      ('10:', 600),
      ('1:30', 90),
      ('90:00', 5400),
      ('2:30', 150),
      ('2,30', 150),
      ('2.30', 150),
      ('2,5', 150),
      ('0:45', 45),
      ('2:60', null),
      ('2:301', null),
      ('', null),
    ]) {
      expect(rest.parse(text), seconds, reason: '"$text"');
    }
    expect(rest.format(90, const Formats('en')), '1:30');
    expect(rest.format(605, const Formats('en')), '10:05');
  });

  test('what is written is read as the same number, in every language', () {
    for (final language in ['de', 'en', 'pl']) {
      for (final kind in const [
        NumberKind.whole(),
        NumberKind.decimal(3),
        NumberKind.clock(),
      ]) {
        for (var value = 0; value < 20000; value += 7) {
          expect(kind.parse(kind.format(value, Formats(language))), value);
        }
      }
    }
  });
}
