// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/day.dart';

/// For how many days "No backup for a week" stays away once the user has put
/// it off. Our own choice (D-056): as long as it takes to come.
const reminderPause = 7;

final _day = RegExp(r'^\d{4}-\d\d-\d\d$');

/// Whether the reminder that was put off on the day [since] still stays away.
/// Anything that is no day counts as never put off.
///
/// By the days of the calendar, so it comes back at midnight. A day that lies
/// further ahead than a flight to the west explains was stored while the clock
/// was wrong, and must not silence the reminder for years.
bool isReminderPutOff(Object? since, {required String today}) {
  if (since is! String || !_day.hasMatch(since)) return false;
  final days = daysSince(since, today: today);
  return days >= -1 && days < reminderPause;
}
