// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// How long things stay in the bin. In words, with the limits:
/// `docs/DATA_FORMAT.md`, "The bin".
///
/// The clock of the phone can be wrong, and nothing on the phone can tell a
/// long holiday from a clock that jumped. So the bin does not compare dates. It
/// adds up the time between one look and the next (at every start of the app),
/// and believes only a little of it at once.
library;

/// What the bin promises.
const binDays = 28;

/// A look adds at most this much, however long ago the last one was. So a
/// clock that jumps forward by years costs three days and not the bin.
const binMostAtOnce = Duration(days: 3);

/// Erased from here on. The days on top of the promise are what a wrong clock
/// can cost: three when it is set right after it was behind, and three when it
/// is ahead now. So a thing really had its four weeks.
const binTime = Duration(days: binDays + 6);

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

/// "gone in 27 days". The days on top are spread over the four weeks, so that
/// the number goes down from the first day on and never promises too much.
int daysLeft(Duration counted) =>
    (binDays * (1 - counted.inMilliseconds / binTime.inMilliseconds))
        .round()
        .clamp(1, binDays);
