// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/progress/statistics.dart';

void main() {
  test('the median is the one of the sorted list', () {
    final random = Random(1);
    for (var length = 1; length < 60; length++) {
      final values = [
        // Many of them are the same.
        for (var i = 0; i < length; i++) random.nextInt(12) - 5.5,
      ];
      final sorted = [...values]..sort();
      final half = length ~/ 2;
      expect(
        medianOf(values),
        length.isOdd ? sorted[half] : (sorted[half - 1] + sorted[half]) / 2,
      );
    }
  });

  test("the errors are close to the tables of Student's t", () {
    const tables = {
      Sureness.normal: {4: 2.132, 10: 1.812, 30: 1.697},
      Sureness.high: {4: 2.776, 10: 2.228, 30: 2.042},
      Sureness.veryHigh: {4: 4.604, 10: 3.169, 30: 2.750},
    };
    for (final MapEntry(key: sureness, value: rows) in tables.entries) {
      for (final MapEntry(key: freedom, value: table) in rows.entries) {
        expect(sureness.errors(freedom), closeTo(table, table * 0.02));
      }
    }
    expect(Sureness.normal.errors(0), double.infinity);
  });

  test('the line uses the real days, not the order of the workouts', () {
    final line = TrendLine.through(const [
      (day: 0, value: 100),
      (day: 2, value: 101),
      (day: 40, value: 120),
      (day: 60, value: 130),
    ], smallestScatter: 1)!;
    expect(line.change.amount, closeTo(30, 0.001));
    expect(line.start.value, closeTo(100, 0.001));
    expect(line.end.day, 60);
  });

  test('without a line: too few dots, or all on one day', () {
    expect(
      TrendLine.through(const [
        (day: 1, value: 1),
        (day: 2, value: 2),
      ], smallestScatter: 1),
      isNull,
    );
    expect(
      TrendLine.through([
        for (var i = 0; i < 9; i++) (day: 3, value: i + 0.0),
      ], smallestScatter: 1),
      isNull,
    );
  });

  test('one wild dot hardly moves the line', () {
    final line = TrendLine.through([
      for (var i = 0; i < 20; i++)
        (day: i * 3, value: i == 18 ? 10.0 : 100.0 + i % 2),
    ], smallestScatter: 1)!;
    expect(line.change.amount.abs(), lessThan(3));
  });

  test('bad days in a row make a statement less sure', () {
    Change of(List<double> values) => TrendLine.through([
      for (final (i, it) in values.indexed) (day: i, value: it),
    ], smallestScatter: 0.1)!.change;
    final mixed = of([for (var i = 0; i < 24; i++) i.isEven ? 9 : 11]);
    final inRows = of([for (var i = 0; i < 24; i++) i ~/ 4 % 2 == 0 ? 9 : 11]);
    expect(inRows.error, greaterThan(mixed.error * 1.5));
  });
}
