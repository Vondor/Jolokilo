// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// How long things stay in the bin. In words, with the limits:
/// `docs/DATA_FORMAT.md`, "The bin".
///
/// The clock of the phone can be wrong, and nothing on the phone can tell a
/// long holiday from a clock that jumped. So the bin does not compare two dates
/// that are four weeks apart. It adds up the time from one look to the next (at
/// every start of the app), and believes at most a week of it at once.
library;

/// Erased from here on: the four weeks the bin promises.
const binTime = Duration(days: 28);

/// A look adds at most this much, however long ago the last one was. So whoever
/// opens the app once a week gets exactly four weeks, and a clock that jumps
/// forward by years costs one of them and not the bin.
const binMostAtOnce = Duration(days: 7);

/// What a thing has [counted] at this look. A clock that went back takes away
/// all it went back; at worst the four weeks start again.
Duration countedNow(
  Duration counted, {
  required DateTime lastLook,
  required DateTime now,
}) {
  final passed = now.difference(lastLook);
  final sum = counted + (passed > binMostAtOnce ? binMostAtOnce : passed);
  return sum.isNegative ? Duration.zero : sum;
}

/// "gone in 27 days": what is left of the four weeks, rounded up.
int daysLeft(Duration counted) =>
    ((binTime - counted).inMilliseconds / Duration.millisecondsPerDay)
        .ceil()
        .clamp(1, binTime.inDays);
