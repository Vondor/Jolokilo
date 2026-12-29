// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/moment.dart';
import '../model/records.dart';

/// A set that counted: finished workout, no warm-up.
typedef DoneSet = ({Effort done, String workoutId, Moment workoutStarted});

/// The best set ever and the best one of the last workout.
typedef ResultsSoFar = ({Effort best, Effort latest, Moment latestStarted});

/// Which of two sets of the same exercise is the better one, for people: more
/// weight first, then more repetitions or a longer time. Below zero if [a] is.
int compareEfforts(Effort a, Effort b) {
  int more(int? a, int? b) => (b ?? 0).compareTo(a ?? 0);
  final weight = more(a.weightGrams, b.weightGrams);
  if (weight != 0) return weight;
  final reps = more(a.reps, b.reps);
  return reps != 0 ? reps : more(a.seconds, b.seconds);
}

/// Null as long as there is nothing to show.
ResultsSoFar? resultsSoFar(List<DoneSet> sets) {
  if (sets.isEmpty) return null;
  Effort bestOf(Iterable<DoneSet> sets) => sets
      .map((set) => set.done)
      .reduce((a, b) => compareEfforts(a, b) <= 0 ? a : b);
  final last = sets.reduce(
    (a, b) => a.workoutStarted.utc.isBefore(b.workoutStarted.utc) ? b : a,
  );
  return (
    best: bestOf(sets),
    latest: bestOf(sets.where((set) => set.workoutId == last.workoutId)),
    latestStarted: last.workoutStarted,
  );
}
