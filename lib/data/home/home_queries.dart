// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/records.dart';
import '../../domain/plans/next_plan.dart';
import '../../domain/plans/plan_library.dart';
import '../../domain/workout/duration.dart';
import '../../domain/workout/workout_view.dart';
import '../backup/backups.dart';
import '../columns.dart';
import '../database.dart';
import '../history/history_queries.dart';
import '../plans/plan_goals.dart';
import '../plans/plan_store.dart';
import '../tables.dart';
import '../workouts/workout_queries.dart';

/// Everything the home screen shows (1.3).
final class HomeContent {
  const HomeContent({
    required this.library,
    required this.next,
    required this.minutes,
    required this.lastDone,
    required this.unfinished,
    required this.newestPast,
    this.reminderPutOffOn,
    this.passwordPutOffOn,
  });

  final PlanLibrary library;
  final NextPlan? next;

  /// About how long [next] takes; null if it has no exercises.
  final int? minutes;

  /// The day of the newest finished workout by the id of the plan.
  final Map<String, String> lastDone;

  /// The workout that has to be continued or finished first. One without any
  /// set is not here: nothing would be lost, and starting another one closes
  /// it.
  final WorkoutView? unfinished;
  final PastEntry? newestPast;

  /// The day on which the user put off "No backup for a week", as stored.
  final Object? reminderPutOffOn;

  /// The same for entering a lost password again.
  final Object? passwordPutOffOn;
}

/// The setting with the day of [putOffBackupReminder].
const backupReminderSetting = 'backup_reminder_put_off';

/// "Remind me in a week", said [on] this day: about a lost password, or about
/// a week without a backup.
Future<void> putOffBackupReminder(
  JolokiloDatabase database, {
  required String on,
  bool ofPassword = false,
}) => database.write(
  (writer) => writer.setSetting(
    ofPassword ? Backups.passwordPutOffSetting : backupReminderSetting,
    on,
  ),
);

Future<Object?> _putOff(Reader reader, String setting) async {
  try {
    return await reader.setting(setting);
  } on FormatException {
    // Not even JSON: as if it was never put off, rather than no first page.
    return null;
  }
}

/// Whether the user has never made or done anything. Something in the bin
/// counts, so "Undo" does not lead back to the first page.
Future<bool> isFirstStart(JolokiloDatabase database) async =>
    (await database.read.sql(
      'SELECT EXISTS (SELECT 1 FROM plan) OR EXISTS (SELECT 1 FROM folder) '
      'OR EXISTS (SELECT 1 FROM workout) '
      'OR EXISTS (SELECT 1 FROM cardio_entry) '
      'OR EXISTS (SELECT 1 FROM measurement) AS used',
    )).single.value(const Field<int>('used')) ==
    0;

Future<HomeContent> readHome(JolokiloDatabase database) async {
  final library = await PlanStore(database).read();
  return database.readTogether((reader) async {
    final trained = await _trained(reader);
    final next = NextPlan.of(library, trained);
    final running = await reader.runningWorkout();
    final view = running == null ? null : await reader.view(running);
    return HomeContent(
      library: library,
      next: next,
      minutes: next == null ? null : await _minutes(reader, next.plan.plan),
      lastDone: {for (final it in trained) it.planId: it.day},
      unfinished: view == null || view.isEmpty ? null : view,
      newestPast: await reader.newestPast(),
      reminderPutOffOn: await _putOff(reader, backupReminderSetting),
      passwordPutOffOn: await _putOff(reader, Backups.passwordPutOffSetting),
    );
  });
}

/// The newest finished workout of every plan, also of those in the archive and
/// in the bin. The same workouts as in the list of past ones: at least one set.
Future<List<PlanTrained>> _trained(Reader reader) async => [
  for (final row in await reader.sql(
    'SELECT p.id AS plan_id, p.folder_id, p.position, '
    'max(w.started_utc_ms) AS started_utc_ms, w.started_offset_min, '
    'w.started_day FROM workout w JOIN plan p ON p.id = w.plan_id '
    "WHERE w.state = 'finished' AND w.deleted_utc_ms IS NULL AND EXISTS ("
    'SELECT 1 FROM workout_exercise e JOIN logged_set s '
    'ON s.workout_exercise_id = e.id '
    'WHERE e.workout_id = w.id AND s.deleted_utc_ms IS NULL) '
    'GROUP BY p.id',
  ))
    PlanTrained(
      planId: row.value(const Field('plan_id')),
      folderId: row.value(const Field('folder_id')),
      position: row.value(const Field('position')),
      started: row.moment(Workouts.started).utc,
      day: row.value(const Field('started_day')),
    ),
];

Future<int?> _minutes(Reader reader, Plan plan) async => aboutMinutes(
  [
    for (final row in await reader.all(
      PlanExercises.table,
      where: [PlanExercises.planId(plan.id)],
      orderBy: 'position, rowid',
    ))
      await reader.withGoals(row),
  ],
  past: [
    for (final row in await reader.sql(
      'SELECT w.ended_utc_ms - w.started_utc_ms AS length_ms, '
      '(SELECT coalesce(sum(planned_sets), 0) FROM workout_exercise '
      'WHERE workout_id = w.id) AS planned, '
      '(SELECT count(*) FROM workout_exercise e JOIN logged_set s '
      'ON s.workout_exercise_id = e.id WHERE e.workout_id = w.id '
      'AND s.deleted_utc_ms IS NULL '
      'AND coalesce(s.warmup_by_user, s.is_warmup) = 0) AS done '
      "FROM workout w WHERE w.plan_id = ? AND w.state = 'finished' "
      'AND w.deleted_utc_ms IS NULL ORDER BY w.started_utc_ms DESC LIMIT ?',
      [plan.id, pastLengthsAsked],
    ))
      PastLength(
        length: Duration(milliseconds: row.value(const Field('length_ms'))),
        sets: row.value(const Field('done')),
        planned: row.value(const Field('planned')),
      ),
  ],
);
