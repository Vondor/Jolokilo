// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/day.dart';
import '../model/records.dart';
import '../progress/exercise_progress.dart' show ProgressSpan;

/// A body part with everything that was measured of it.
final class BodyHistory {
  BodyHistory(this.part, this.entries);

  final BodyPart part;

  /// The newest first.
  final List<Measurement> entries;

  /// The spans of time the chart can show.
  List<ProgressSpan> spans({required String today}) =>
      ProgressSpan.usefulFor(entries.map((it) => it.when.day), today: today);

  /// The oldest first, one for every measurement, also for two on one day.
  List<Measurement> shownIn(ProgressSpan span, {required String today}) => [
    for (final it in entries.reversed)
      if (span.has(it.when.day, today: today)) it,
  ];

  /// So many measurements in one week, and there are daily ups and downs to
  /// even out. Our own choice, as [evenedDays].
  static const _fewestInWeek = 3;

  /// For each day with a measurement the average of that day and the six days
  /// before it; empty if nobody measured often enough. Only what was measured
  /// counts, so after a gap it starts afresh.
  late final List<({String day, double value})> evened = () {
    final all = [for (final it in entries.reversed) it];
    final line = <({String day, double value})>[];
    var isUseful = false;
    var from = 0, sum = 0;
    for (final (to, it) in all.indexed) {
      sum += it.value;
      while (daysSince(all[from].when.day, today: it.when.day) >= evenedDays) {
        sum -= all[from++].value;
      }
      // Once a day, after its last measurement.
      if (all.elementAtOrNull(to + 1)?.when.day == it.when.day) continue;
      final count = to + 1 - from;
      isUseful |= count >= _fewestInWeek;
      line.add((day: it.when.day, value: sum / count));
    }
    return isUseful && line.length > 1
        ? line
        : const <({String day, double value})>[];
  }();
}

const evenedDays = 7;
