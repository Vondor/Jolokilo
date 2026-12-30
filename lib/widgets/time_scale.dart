// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Where things stand in a chart over time. No drawing here.
library;

import 'dart:math';

import '../domain/model/day.dart';

/// The days from the left to the right edge. The same number of days is the
/// same width everywhere, so the distance between two dots is the real time
/// between them. Days are those of the wall calendar: a day with a change to
/// summer time is as wide as any other.
final class DayScale {
  DayScale(this.first, this.last) : days = daysSince(first, today: last);

  final String first;
  final String last;
  final int days;

  /// 0 at the left edge, 1 at the right one. A single day stands in the
  /// middle.
  double of(String day) =>
      days <= 0 ? 0.5 : daysSince(first, today: day) / days;

  /// Days for the labels between the first and the last one: the start of each
  /// month, of each quarter or of each year.
  List<DateTime> between() {
    final from = DateTime.parse(first), to = DateTime.parse(last);
    final months = days <= 130
        ? 1
        : days <= 800
        ? 3
        : 12;
    return [
      for (
        var it = DateTime(from.year, from.month - (from.month - 1) % months);
        !it.isAfter(to);
        it = DateTime(it.year, it.month + months)
      )
        if (it.isAfter(from) && it.isBefore(to)) it,
    ];
  }
}

/// The numbers from the lower to the upper edge, with round numbers at the
/// lines.
final class ValueScale {
  factory ValueScale(
    Iterable<double> values, {
    required double unit,
    required double leastRange,
  }) {
    var low = values.reduce(min), high = values.reduce(max);
    // Without this, 0.5 kg would look like a mountain.
    final missing = leastRange - (high - low);
    if (missing > 0) {
      low = max(0, low - missing / 2);
      high = low + leastRange;
    }
    for (var power = 1.0; ; power *= 10) {
      for (final round in const [1, 2, 5]) {
        final step = unit * round * power;
        final from = (low / step + _almost).floor();
        final to = max(from + 1, (high / step - _almost).ceil());
        if (to - from <= _mostSteps) {
          return ValueScale._(from * step, to * step, [
            for (var i = from; i <= to; i++) i * step,
          ]);
        }
      }
    }
  }

  const ValueScale._(this.low, this.high, this.lines);

  static const _mostSteps = 4;

  /// So that 100 kg stay on the line for 100 kg after dividing.
  static const _almost = 1e-9;

  final double low;
  final double high;
  final List<double> lines;

  /// 0 at the lower edge, 1 at the upper one.
  double of(double value) => (value - low) / (high - low);
}
