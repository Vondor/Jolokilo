// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/backup/reminder.dart';

void main() {
  test('put off: quiet for seven days of the calendar, then there again', () {
    for (final (today, isPutOff) in [
      ('2026-12-29', true),
      ('2027-01-04', true),
      ('2027-01-05', false),
      ('2027-03-01', false),
    ]) {
      expect(
        isReminderPutOff('2026-12-29', today: today),
        isPutOff,
        reason: today,
      );
    }
    // Over the start of summer time, with a day of only 23 hours.
    expect(isReminderPutOff('2027-03-25', today: '2027-03-31'), isTrue);
    expect(isReminderPutOff('2027-03-25', today: '2027-04-01'), isFalse);
  });

  test('a flight to the west does not bring it back, a wrong clock does', () {
    expect(isReminderPutOff('2026-12-30', today: '2026-12-29'), isTrue);
    expect(isReminderPutOff('2026-12-31', today: '2026-12-29'), isFalse);
    expect(isReminderPutOff('2040-01-01', today: '2026-12-29'), isFalse);
  });

  test('anything that is no day: never put off', () {
    for (final odd in [null, 7, true, '', 'soon', '29.12.2026', <String>[]]) {
      expect(isReminderPutOff(odd, today: '2026-12-29'), isFalse);
    }
  });
}
