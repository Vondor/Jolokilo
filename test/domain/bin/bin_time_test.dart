// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/bin/bin_time.dart';

void main() {
  final start = DateTime.utc(2026, 12, 1);

  /// Looks after each of these numbers of days, from [counted] days on.
  double after(List<num> gaps, {num counted = 0}) {
    Duration days(num days) => Duration(minutes: (days * 1440).round());
    var (sum, clock) = (days(counted), start);
    for (final gap in gaps) {
      final now = clock.add(days(gap));
      sum = countedNow(sum, lastLook: clock, now: now);
      clock = now;
    }
    return sum.inMinutes / 1440;
  }

  test('days are added up, at most seven at once', () {
    expect(after([1, 2, 7, 0.5]), 10.5);
    expect(after([7.25]), 7);
    expect(after([3650]), 7);
    expect(after([7, 7, 7, 7]), binTime.inDays);
  });

  test('a clock that goes back takes away what it went back', () {
    expect(after([-2], counted: 20), 18);
    expect(after([2, -2], counted: 20), 20);
    expect(after([3650, -3650], counted: 20), 0);
    expect(after([-3650, 3650], counted: 20), 7);
  });

  test('days left: what is missing to 28, rounded up', () {
    expect(
      [for (var day = 0; day < 28; day++) daysLeft(Duration(days: day))],
      [for (var left = 28; left > 0; left--) left],
    );
    expect(daysLeft(const Duration(minutes: 1)), 28);
    expect(daysLeft(const Duration(days: 1, milliseconds: 1)), 27);
    expect(daysLeft(const Duration(days: 26, hours: 23)), 2);
    // Waits for something else, or for the next look.
    expect(daysLeft(const Duration(days: 28)), 1);
    expect(daysLeft(const Duration(days: 99)), 1);
  });
}
