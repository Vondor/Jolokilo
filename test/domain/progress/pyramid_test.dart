// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import 'made_up_people.dart';

/// Sets of different weights in one workout (D-059): the trend is that of the
/// heaviest one, whatever stands around it.
void main() {
  Trend trend(List<Effort> Function(int week, int index) setsOf) {
    final days = [
      for (var (day, i) = (0, 0); day < 91; day += i++ % 2 == 0 ? 3 : 4) day,
    ];
    final values = valuesOf([
      for (final (index, day) in days.indexed)
        workoutOn(day, setsOf(day ~/ 7, index)),
    ], now: onDay(90));
    return trendOf(values, now: onDay(90), moreIsStronger: true);
  }

  /// The heaviest set of a week, for each direction.
  final tops = {
    TrendState.flat: (int week, int index) => kilos(60, 8 - index % 2),
    TrendState.rising: (int week, int index) => kilos(60 + 1.25 * week, 8),
    TrendState.falling: (int week, int index) => kilos(80 - 1.25 * week, 8),
  };
  final shapes = <String, List<Effort> Function(Effort top)>{
    'rising': (top) => [_part(top, 0.65, 12), _part(top, 0.85, 10), top],
    'falling': (top) => [top, _part(top, 0.85, 10), _part(top, 0.65, 12)],
    'up and down': (top) => [
      _part(top, 0.8, 10),
      top,
      _part(top, 0.8, 10),
      _part(top, 0.6, 15),
    ],
  };
  for (final MapEntry(key: state, value: topOf) in tops.entries) {
    for (final MapEntry(key: shape, value: around) in shapes.entries) {
      test('a pyramid, $shape, says the same as its top: ${state.name}', () {
        final alone = trend((week, index) => [topOf(week, index)]);
        final pyramid = trend((week, index) => around(topOf(week, index)));
        expect(alone.state, state);
        expect(pyramid.state, state);
        expect(pyramid.measure, alone.measure);
        expect(pyramid.percent, closeTo(alone.percent, 1));
      });
    }
  }

  test('changing from the same sets to a pyramid is no loss', () {
    final changed = trend(
      (week, index) => week < 6
          ? List.filled(3, kilos(60, 8 - index % 2))
          : shapes['rising']!(kilos(60, 8 - index % 2)),
    );
    expect(changed.state, TrendState.flat);
  });

  test('one workout that ended before the top turns nothing around', () {
    final early = trend((week, index) {
      final sets = shapes['rising']!(tops[TrendState.flat]!(week, index));
      return index == 12 ? sets.sublist(0, 2) : sets;
    });
    expect(early.state, isNot(TrendState.falling));
    expect(early.state, isNot(TrendState.rising));
  });
}

Effort _part(Effort top, double share, int reps) => Effort(
  weightGrams: (top.weightGrams! * share / 2500).round() * 2500,
  reps: reps,
);
