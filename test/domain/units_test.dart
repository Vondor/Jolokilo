// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/kilos.dart';
import 'package:jolokilo/domain/model/moment.dart';

void main() {
  test('kilos go to grams and back without a change', () {
    const same = {
      '82.5': 82500,
      '1.25': 1250,
      '0.5': 500,
      '0': 0,
      '100': 100000,
      '0.001': 1,
      '20.05': 20050,
    };
    for (final MapEntry(key: kilos, value: grams) in same.entries) {
      expect(gramsFromKilos(kilos), grams);
      expect(kilosFromGrams(grams), kilos);
    }
    // Every weight up to 300 kg in steps of 5 g.
    for (var grams = 0; grams <= 300000; grams += 5) {
      expect(gramsFromKilos(kilosFromGrams(grams)), grams);
    }
  });

  test('a comma and spaces around are fine, and zeros at the end too', () {
    expect(gramsFromKilos(' 82,5 '), 82500);
    expect(gramsFromKilos('82.'), 82000);
    expect(gramsFromKilos('82.500'), 82500);
    expect(kilosFromGrams(82500, separator: ','), '82,5');
  });

  test('what is no weight gives nothing instead of a guess', () {
    for (final text in [
      '',
      '.',
      ',5',
      '-5',
      '8 2',
      '1.2345',
      '1e3',
      '1.000,5',
    ]) {
      expect(gramsFromKilos(text), isNull, reason: text);
    }
    expect(() => kilosFromGrams(-1), throwsArgumentError);
  });

  test('the day is the one at the place, over midnight and clock changes', () {
    Moment at(String utc, int offset) =>
        Moment(DateTime.parse(utc), offsetMinutes: offset);
    expect(at('2026-12-29T22:59:59Z', 60).day, '2026-12-29');
    expect(at('2026-12-29T23:00:00Z', 60).day, '2026-12-30');
    expect(at('2026-12-31T23:30:00Z', -300).day, '2026-12-31');
    // The night the clocks go back in Berlin: 02:30 comes twice.
    expect(at('2026-10-25T00:30:00Z', 120).day, '2026-10-25');
    expect(at('2026-10-25T01:30:00Z', 60).day, '2026-10-25');
    // Kathmandu.
    expect(at('2026-01-01T18:15:00Z', 345).day, '2026-01-02');
  });

  test('a moment in local time is the same moment', () {
    final time = DateTime(2026, 7, 1, 18, 30, 0, 123);
    final moment = Moment.here(time);
    expect(moment.utc.isAtSameMomentAs(time), isTrue);
    expect(moment.day, '2026-07-01');
    expect(moment, Moment.here(time.toUtc()));
  });
}
