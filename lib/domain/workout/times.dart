// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/moment.dart';
import '../model/records.dart';

/// Rest after a set of an exercise that was added during the workout and so
/// has none in the plan.
const restWithoutPlanSeconds = 120;

/// After this long without a set, a workout counts as left behind: it then
/// ended with its last set, not when the user came back to close it.
const leftBehindAfter = Duration(hours: 1);

extension RestRules on RunningRest {
  Duration get length => ends.difference(started);

  /// What is left at [now], never below zero. The end is a point in time, so
  /// nothing drifts while the app sleeps. If the clock was turned back to
  /// before the start, nobody knows what is left; the rest is over then,
  /// instead of standing still. The phone's own small corrections don't count.
  Duration left(DateTime now) {
    final left = ends.difference(now);
    if (left.isNegative || left > length + const Duration(seconds: 5)) {
      return Duration.zero;
    }
    return left > length ? length : left;
  }

  bool isOver(DateTime now) => left(now) == Duration.zero;

  /// [by] is added to what is left at [now]: a rest that is over starts again
  /// with it, and one that is shortened too far is over.
  RunningRest changed(Duration by, DateTime now) {
    final left = this.left(now) + by;
    return RunningRest(
      workoutId: workoutId,
      setId: setId,
      started: now.isBefore(started) ? now : started,
      ends: now.add(left.isNegative ? Duration.zero : left),
    );
  }
}

/// When a workout ended that is finished at [now]. Never before its last set
/// or its start, whatever happened to the clock.
Moment endOfWorkout({
  required Moment started,
  required Moment lastSet,
  required Moment now,
}) {
  final last = lastSet.utc.isBefore(started.utc) ? started : lastSet;
  final since = now.utc.difference(last.utc);
  return since.isNegative || since > leftBehindAfter ? last : now;
}
