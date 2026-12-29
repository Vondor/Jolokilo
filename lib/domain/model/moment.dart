// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// A point in time together with the clock of the place where it happened.
///
/// A set lifted at 23:50 in Berlin stays on that day, also when the phone is
/// in another time zone later.
final class Moment {
  /// Milliseconds are kept, anything finer is dropped.
  Moment(DateTime time, {required this.offsetMinutes})
    : utc = DateTime.fromMillisecondsSinceEpoch(
        time.millisecondsSinceEpoch,
        isUtc: true,
      );

  /// Now, with the offset the phone's clock has now.
  factory Moment.now() => Moment.here(DateTime.now());

  /// [time] with the offset the phone's clock has at that time.
  factory Moment.here(DateTime time) =>
      Moment(time, offsetMinutes: time.toLocal().timeZoneOffset.inMinutes);

  final DateTime utc;

  /// Minutes the local clock was ahead of UTC: 60 in Berlin in winter.
  final int offsetMinutes;

  /// The day on the wall calendar of that place, as `2026-12-29`.
  String get day =>
      utc.add(Duration(minutes: offsetMinutes)).toIso8601String().split('T')[0];

  @override
  bool operator ==(Object other) =>
      other is Moment &&
      other.utc == utc &&
      other.offsetMinutes == offsetMinutes;

  @override
  int get hashCode => Object.hash(utc, offsetMinutes);

  @override
  String toString() => '$utc, $offsetMinutes min ahead';
}
