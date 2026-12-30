// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/widgets/time_chart.dart';
import 'package:jolokilo/widgets/time_scale.dart';

void main() {
  group('days', () {
    test('ten days are ten times as wide as one, however many dots', () {
      final scale = DayScale('2026-10-01', '2026-10-21');
      double way(String a, String b) => scale.of(b) - scale.of(a);
      expect(scale.of('2026-10-01'), 0);
      expect(scale.of('2026-10-21'), 1);
      expect(way('2026-10-01', '2026-10-02'), closeTo(1 / 20, 1e-12));
      expect(
        way('2026-10-02', '2026-10-12'),
        closeTo(10 * way('2026-10-01', '2026-10-02'), 1e-12),
      );
    });

    test('changes to and from summer time make no day shorter or longer', () {
      for (final (before, day, after, first, last) in [
        ('2026-03-28', '2026-03-29', '2026-03-30', '2026-03-01', '2026-04-10'),
        ('2026-10-24', '2026-10-25', '2026-10-26', '2026-10-01', '2026-11-10'),
      ]) {
        final scale = DayScale(first, last);
        expect(
          scale.of(day) - scale.of(before),
          closeTo(scale.of(after) - scale.of(day), 1e-12),
        );
      }
      // The same evening hour before and after the clock went forward.
      final saturday = Moment(
        DateTime.utc(2026, 3, 28, 22, 30),
        offsetMinutes: 60,
      );
      final sunday = Moment(
        DateTime.utc(2026, 3, 29, 21, 30),
        offsetMinutes: 120,
      );
      expect((saturday.day, sunday.day), ('2026-03-28', '2026-03-29'));
    });

    test('leap years and years of data', () {
      final scale = DayScale('2023-01-01', '2027-01-01');
      expect(scale.days, 1461);
      expect(scale.of('2025-01-01'), closeTo(731 / 1461, 1e-12));
      expect(scale.between().map((it) => it.year), [2024, 2025, 2026]);
    });

    test('a single day stands in the middle', () {
      final scale = DayScale('2026-12-29', '2026-12-29');
      expect(scale.of('2026-12-29'), 0.5);
      expect(scale.between(), isEmpty);
    });

    test('labels at the start of months, also over new year', () {
      expect(
        DayScale(
          '2026-11-15',
          '2027-02-10',
        ).between().map((it) => (it.month, it.day)),
        [(12, 1), (1, 1), (2, 1)],
      );
      // For a year the quarters.
      expect(
        DayScale('2026-02-10', '2026-12-29').between().map((it) => it.month),
        [4, 7, 10],
      );
    });
  });

  group('numbers', () {
    ValueScale of(List<double> values, {double unit = 1, double least = 0}) =>
        ValueScale(values, unit: unit, leastRange: least);

    test('round lines around the values, as in the approved picture', () {
      final scale = of([107667, 129000], unit: 1000, least: 16000);
      expect(scale.lines, [100000, 110000, 120000, 130000]);
      expect(scale.of(100000), 0);
      expect(scale.of(130000), 1);
    });

    test('a value on the edge needs no further line', () {
      expect(of([100, 110]).lines, [100, 105, 110]);
      expect(of([10, 14]).lines, [10, 11, 12, 13, 14]);
    });

    test('a tiny change stays tiny, and nothing lies below zero', () {
      final scale = of([80, 80.5], least: 12);
      expect(scale.of(80.5) - scale.of(80), lessThan(0.05));
      expect(of([0, 0]).low, 0);
      expect(of([0, 0, 1], least: 9).low, 0);
    });

    test('everything has its place, few lines, whatever comes', () {
      for (final low in [0.0, 1.0, 7.0, 99.0, 1234.0]) {
        for (final range in [0.0, 1.0, 3.0, 17.0, 480.0, 9999.0]) {
          final scale = of([low, low + range]);
          expect(scale.low, lessThanOrEqualTo(low));
          expect(scale.high, greaterThanOrEqualTo(low + range));
          expect(scale.lines.length, inInclusiveRange(2, 5));
        }
      }
    });
  });

  test('more than two weeks are a gap', () {
    TimeDot on(String day) => (day: day, value: 1);
    expect(TimeChart.hasGap([on('2026-12-01'), on('2026-12-15')]), isFalse);
    expect(TimeChart.hasGap([on('2026-12-01'), on('2026-12-16')]), isTrue);
    expect(TimeChart.hasGap([on('2026-12-01')]), isFalse);
  });
}
