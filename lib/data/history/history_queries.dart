// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/workout/duration.dart';
import '../database.dart';
import '../tables.dart';
import '../workouts/workout_queries.dart';

/// Something the user has done: a line in the list of past workouts.
sealed class PastEntry {
  const PastEntry();

  Moment get when;
}

final class PastTraining extends PastEntry {
  const PastTraining(this.workout, {required this.sets});

  final Workout workout;

  /// Without warm-ups.
  final int sets;

  @override
  Moment get when => workout.started;

  /// Null if it is not known, see [minutesBetween].
  int? get minutes => minutesBetween(workout.started.utc, workout.ended!.utc);
}

final class PastCardio extends PastEntry {
  const PastCardio(this.entry);

  final CardioEntry entry;

  @override
  Moment get when => entry.when;
}

/// The questions about past workouts and cardio together.
extension HistoryQueries on Reader {
  /// By day, the newest first. The day is the one at the place where it
  /// happened: after a long flight it can be earlier than that of the workout
  /// before, and the days must still stand in their order.
  Future<List<PastEntry>> history() async =>
      [
        for (final it in await pastWorkouts())
          PastTraining(it.workout, sets: it.sets),
        for (final it in await all(CardioEntries.table)) PastCardio(it),
      ]..sort((a, b) {
        final byDay = b.when.day.compareTo(a.when.day);
        return byDay != 0 ? byDay : b.when.utc.compareTo(a.when.utc);
      });

  /// What was done last, or null if nothing was.
  Future<PastEntry?> newestPast() async {
    final workout = (await pastWorkouts(limit: 1)).firstOrNull;
    final cardio = (await all(
      CardioEntries.table,
      orderBy: 'done_utc_ms DESC',
      limit: 1,
    )).firstOrNull;
    if (cardio != null &&
        (workout == null ||
            cardio.when.utc.isAfter(workout.workout.started.utc))) {
      return PastCardio(cardio);
    }
    return workout == null
        ? null
        : PastTraining(workout.workout, sets: workout.sets);
  }
}
