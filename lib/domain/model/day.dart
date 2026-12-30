// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Days on the wall calendar, written as `2026-12-29`. No clock is involved,
/// so midnight, summer time and other time zones can't shift them.
library;

/// How many days [day] lies before [today]; below zero if it comes after.
int daysSince(String day, {required String today}) =>
    _noon(today).difference(_noon(day)).inDays;

/// The day so many [days] after [day].
String dayAfter(String day, int days) =>
    dayWritten(_noon(day).add(Duration(days: days)));

DateTime _noon(String day) => DateTime.parse('${day}T12:00:00Z');

/// The day of [date] as `2026-12-29`, whatever its time and zone.
String dayWritten(DateTime date) => date.toIso8601String().split('T').first;
