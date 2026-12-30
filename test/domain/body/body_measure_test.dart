// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/body/body_measure.dart';
import 'package:jolokilo/domain/model/moment.dart';

void main() {
  test('comma and point, exactly to the gram', () {
    for (final (text, grams) in [
      ('80.9', 80900),
      ('80,9', 80900),
      ('80', 80000),
      ('80,', 80000),
      ('80.905', 80905),
      ('080,50', 80500),
      ('20', 20000),
      ('500', 500000),
    ]) {
      expect(bodyGramsFrom(text), grams, reason: text);
    }
  });

  test('no number, too little or too much is nothing', () {
    for (final text in [
      '', ' ', ',', '.', '0', '8,09', '19.999', '500.001', '809', '1234567', //
      '80.9.1', '80,9,', '80.9001', '-80', 'eighty',
    ]) {
      expect(bodyGramsFrom(text), isNull, reason: text);
    }
  });

  group('when it was measured', () {
    Moment at(String utc) =>
        Moment(DateTime.parse('${utc}Z'), offsetMinutes: 60);
    final now = at('2026-12-29T17:42:10');

    test('today is now', () {
      expect(measuredOn('2026-12-29', now: now), now);
      expect(
        measuredOn('2026-12-29', now: now, before: at('2026-12-01T06:00:00')),
        now,
      );
    });

    test('the day an entry had keeps its time', () {
      final before = at('2026-12-24T06:10:00');
      expect(measuredOn('2026-12-24', now: now, before: before), before);
      final today = at('2026-12-29T06:10:00');
      expect(measuredOn('2026-12-29', now: now, before: today), today);
    });

    test('another day is noon there, in summer and winter', () {
      for (final day in ['2026-07-01', '2026-12-28', '2024-02-29']) {
        final when = measuredOn(day, now: now);
        expect(when.day, day);
        expect(
          when.utc.add(Duration(minutes: when.offsetMinutes)),
          DateTime.parse('${day}T12:00:00Z'),
        );
      }
    });
  });

  test('the keys never change', () {
    expect(
      [
        for (final it in BodyMeasure.values)
          (it.id, it.unit.stored, it.position),
      ],
      [('weight', 'g', 0)],
    );
    expect(BodyMeasure.of('weight'), BodyMeasure.weight);
    expect(BodyMeasure.of('something'), isNull);
  });
}
