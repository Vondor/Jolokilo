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

  test('days are added up, at most three at once', () {
    expect(after([1, 2, 3, 0.5]), 6.5);
    expect(after([4]), 3);
    expect(after([3650]), 3);
  });

  test('a clock that goes back takes away what it went back', () {
    expect(after([-2], counted: 20), 18);
    expect(after([2, -2], counted: 20), 20);
    expect(after([3650, -3650], counted: 20), 0);
    expect(after([-3650, 3650], counted: 20), 3);
  });

  test('days left: from 28 down to 1, and never more than there are', () {
    final left = [
      for (var day = 0; day <= 34; day++) daysLeft(Duration(days: day)),
    ];
    expect(left.take(4), [28, 27, 26, 26]);
    expect(left.toSet(), {for (var it = 28; it > 0; it--) it});
    for (final (day, it) in left.indexed) {
      if (day < 34) expect(it, lessThanOrEqualTo(34 - day));
    }
    expect(daysLeft(const Duration(days: 99)), 1);
  });
}
