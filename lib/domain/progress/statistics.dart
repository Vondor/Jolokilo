// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Plain statistics for a few dots on a time line: a straight line through
/// them, how far they lie from it, and how sure that makes the line.
library;

import 'dart:math';
import 'dart:typed_data';

/// A dot: days on the calendar, and the number.
typedef Dot = ({int day, double value});

double medianOf(Iterable<double> values) {
  final some = Float64List.fromList(values.toList(growable: false));
  final half = some.length ~/ 2;
  final upper = _putInPlace(some, half);
  return some.length.isOdd
      ? upper
      : (Float64List.sublistView(some, 0, half).reduce(max) + upper) / 2;
}

/// Gives the value that stands at [place] once [some] is sorted, with nothing
/// larger before it. Sorts only what it has to: whoever trains an exercise
/// every day has 4,000 slopes, and a trend looks at them a hundred times.
double _putInPlace(Float64List some, int place) {
  var from = 0, to = some.length - 1;
  while (from < to) {
    final middle = some[(from + to) ~/ 2];
    var i = from, j = to;
    while (i <= j) {
      while (some[i] < middle) {
        i++;
      }
      while (some[j] > middle) {
        j--;
      }
      if (i <= j) {
        final it = some[i];
        some[i++] = some[j];
        some[j--] = it;
      }
    }
    if (place <= j) {
      to = j;
    } else if (place >= i) {
      from = i;
    } else {
      break;
    }
  }
  return some[place];
}

double meanOf(Iterable<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

/// How sure a statement has to be. The number is that of the normal
/// distribution for the chance named.
enum Sureness {
  /// Wrong by chance in 1 of 20 looks.
  normal(1.644854),

  /// In 1 of 40.
  high(1.959964),

  /// In 1 of 200.
  veryHigh(2.575829);

  const Sureness(this._z);
  final double _z;

  /// How many standard errors a number must be away from zero. More, if the
  /// scatter is known from only a few dots ([freedom]): Student's t, by the
  /// Cornish-Fisher expansion, within 2 % of the tables from 4 on.
  double errors(int freedom) {
    if (freedom < 1) return double.infinity;
    final z = _z, v = freedom.toDouble();
    num p(int power) => pow(z, power);
    return z +
        (p(3) + z) / (4 * v) +
        (5 * p(5) + 16 * p(3) + 3 * z) / (96 * v * v) +
        (3 * p(7) + 19 * p(5) + 17 * p(3) - 15 * z) / (384 * v * v * v);
  }
}

/// How far a dot may lie from the others, in their usual distance, before it
/// is moved to that border. So one bad day neither makes a trend nor hides one.
const _farthest = 2.5;

/// Turns the middle distance of dots into a standard deviation.
const _fromMiddleDistance = 1.4826;

List<double> _pulledIn(
  List<double> values,
  List<double> expected,
  double smallestScatter,
) {
  final usual = max(
    smallestScatter,
    _fromMiddleDistance *
        medianOf([
          for (final (i, it) in values.indexed) (it - expected[i]).abs(),
        ]),
  );
  return [
    for (final (i, it) in values.indexed)
      it.clamp(
        expected[i] - _farthest * usual,
        expected[i] + _farthest * usual,
      ),
  ];
}

/// Good and bad days come in rows, and a weight stays the same for weeks. Then
/// ten workouts say less than ten independent ones, and an error that was
/// computed as if they were independent has to grow by this factor. [off] is
/// how far each dot lies from what was expected, in the order of time.
///
/// The usual correction for a first-order autocorrelation, with the one for
/// few dots; never below 1.
double _rowFactor(List<double> off) {
  var together = 0.0, alone = 0.0;
  for (var i = 0; i < off.length; i++) {
    alone += off[i] * off[i];
    if (i > 0) together += off[i] * off[i - 1];
  }
  if (alone == 0) return 1;
  final measured = together / alone;
  final likely = measured + (1 + 4 * measured) / off.length;
  final carried = likely.clamp(0.0, _mostCarried);
  return sqrt((1 + carried) / (1 - carried));
}

/// Rows longer than this would explain, are seen as a real change: somebody
/// who takes more weight halfway and keeps it did get stronger.
const _mostCarried = 0.6;

/// A change and how far it may be wrong.
final class Change {
  const Change(this.amount, this.error, this.freedom);

  final double amount;

  /// The standard error of [amount].
  final double error;
  final int freedom;

  /// The part of the change that is left when everything else was chance; zero
  /// if nothing is left. Has the sign of [amount].
  double sureAmount(Sureness sureness) {
    final left = amount.abs() - sureness.errors(freedom) * error;
    return left <= 0 ? 0 : left * amount.sign;
  }

  /// How big the change could still be, up or down.
  double couldBe(Sureness sureness) =>
      amount.abs() + sureness.errors(freedom) * error;
}

double _scatterOf(List<double> off, int freedom, double smallestScatter) =>
    _rowFactor(off) *
    max(
      sqrt(off.fold(0.0, (sum, it) => sum + it * it) / freedom),
      smallestScatter,
    );

/// The straight line through dots on at least two days.
final class TrendLine {
  const TrendLine._(this.start, this.end, this.change);

  /// The line at the first and at the last dot. Nobody lifts less than
  /// nothing, so it is drawn from zero where it would lie below.
  final Dot start;
  final Dot end;

  /// From the first to the last dot.
  final Change change;

  /// Null for fewer than three dots, or if all are on one day.
  /// [smallestScatter]: dots that lie closer to the line are not trusted to
  /// be that exact.
  static TrendLine? through(List<Dot> dots, {required double smallestScatter}) {
    if (dots.length < 3) return null;
    final slopes = [
      for (var i = 0; i < dots.length; i++)
        for (var j = i + 1; j < dots.length; j++)
          if (dots[i].day != dots[j].day)
            (dots[j].value - dots[i].value) / (dots[j].day - dots[i].day),
    ];
    if (slopes.isEmpty) return null;
    final steep = medianOf(slopes);
    final height = medianOf([for (final it in dots) it.value - steep * it.day]);
    final values = _pulledIn(
      [for (final it in dots) it.value],
      [for (final it in dots) height + steep * it.day],
      smallestScatter,
    );

    final middleDay = meanOf([for (final it in dots) it.day.toDouble()]);
    final middle = meanOf(values);
    var spread = 0.0, together = 0.0;
    for (final (i, it) in dots.indexed) {
      spread += pow(it.day - middleDay, 2);
      together += (it.day - middleDay) * (values[i] - middle);
    }
    final slope = together / spread;
    double at(int day) => middle + slope * (day - middleDay);
    final off = [for (final (i, it) in dots.indexed) values[i] - at(it.day)];
    final freedom = dots.length - 2;
    final scatter = _scatterOf(off, freedom, smallestScatter);
    final first = dots.map((it) => it.day).reduce(min);
    final last = dots.map((it) => it.day).reduce(max);
    return TrendLine._(
      (day: first, value: max(0, at(first))),
      (day: last, value: max(0, at(last))),
      Change(
        slope * (last - first),
        scatter / sqrt(spread) * (last - first),
        freedom,
      ),
    );
  }
}

/// How much higher the level of [after] is than that of [before]; both need at
/// least two values.
({double before, double after, Change change}) compareLevels(
  List<double> before,
  List<double> after, {
  required double smallestScatter,
}) {
  List<double> pulled(List<double> values) => _pulledIn(
    values,
    List.filled(values.length, medianOf(values)),
    smallestScatter,
  );
  final a = pulled(before), b = pulled(after);
  final levelA = meanOf(a), levelB = meanOf(b);
  final off = [
    for (final it in a) it - levelA,
    for (final it in b) it - levelB,
  ];
  final freedom = off.length - 2;
  final scatter = _scatterOf(off, freedom, smallestScatter);
  return (
    before: levelA,
    after: levelB,
    change: Change(
      levelB - levelA,
      scatter * sqrt(1 / a.length + 1 / b.length),
      freedom,
    ),
  );
}
