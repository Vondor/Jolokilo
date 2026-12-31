// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What each list of the export holds and how a row of the database becomes
/// an entry of it. The rows are taken as they are stored, not as records, so
/// that nothing the app itself does not understand can stop the export.
library;

import '../../domain/model/records.dart';
import '../columns.dart';

final class ExportList {
  const ExportList(this.name, this.table, {this.hidden, this.more = ''});

  /// In the file.
  final String name;
  final String table;

  /// SQL that says for a row `t` whether it is in the bin, or belongs to
  /// something that is; null for a table where that can't be. Such a row is
  /// written into the part `bin`, so that nobody counts it by mistake.
  final String? hidden;

  /// SQL for rows that are in no part: nothing of them is left but their id.
  String get leftOut => switch (table) {
    'plan' ||
    'exercise' => "(coalesce(t.deleted_with, '') = '${Deletion.erased}')",
    _ => '0',
  };

  /// SQL for more columns.
  final String more;
}

const _itself = '(t.deleted_utc_ms IS NOT NULL)';
const _workoutInBin = 'SELECT id FROM workout WHERE deleted_utc_ms IS NOT NULL';

/// Everything except the settings. The tables of the muscles have no list of
/// their own: they are the field `muscles`.
const exportLists = [
  ExportList('folders', 'folder', hidden: _itself),
  ExportList('plans', 'plan', hidden: _itself),
  ExportList(
    'plan_exercises',
    'plan_exercise',
    hidden:
        '(t.plan_id IN (SELECT id FROM plan WHERE deleted_utc_ms IS NOT NULL))',
  ),
  ExportList(
    'plan_set_goals',
    'plan_set_goal',
    hidden:
        '(t.plan_exercise_id IN (SELECT id FROM plan_exercise WHERE plan_id IN '
        '(SELECT id FROM plan WHERE deleted_utc_ms IS NOT NULL)))',
  ),
  ExportList('workouts', 'workout', hidden: _itself),
  ExportList(
    'workout_exercises',
    'workout_exercise',
    hidden: '(t.workout_id IN ($_workoutInBin))',
    more:
        ", (SELECT group_concat(muscle || ':' || role) "
        'FROM workout_exercise_muscle WHERE workout_exercise_id = t.id) '
        'AS muscles',
  ),
  ExportList(
    'workout_set_goals',
    'workout_set_goal',
    hidden:
        '(t.workout_exercise_id IN '
        '(SELECT id FROM workout_exercise WHERE workout_id IN '
        '($_workoutInBin)))',
  ),
  ExportList(
    'sets',
    'logged_set',
    hidden:
        '(t.deleted_utc_ms IS NOT NULL OR t.workout_exercise_id IN '
        '(SELECT id FROM workout_exercise WHERE workout_id IN '
        '($_workoutInBin)))',
  ),
  ExportList('running_rests', 'running_rest'),
  ExportList('cardio', 'cardio_entry', hidden: _itself),
  ExportList('body_parts', 'body_part', hidden: _itself),
  ExportList(
    'measurements',
    'measurement',
    hidden:
        '(t.deleted_utc_ms IS NOT NULL OR t.body_part_id IN '
        '(SELECT id FROM body_part WHERE deleted_utc_ms IS NOT NULL))',
    more:
        ', (SELECT unit FROM body_part WHERE id = t.body_part_id) '
        'AS value_unit',
  ),
  ExportList('progress_tests', 'progress_test'),
  ExportList('progress_answers', 'progress_answer'),
  ExportList('careful_with', 'careful_with'),
  ExportList(
    'exercises',
    'exercise',
    hidden: _itself,
    more:
        ", (SELECT group_concat(muscle || ':' || role) "
        'FROM exercise_muscle WHERE exercise_id = t.id) AS muscles',
  ),
  ExportList('backup_runs', 'backup_run'),
];

/// Stored as 0 and 1, written as false and true. A test compares this with
/// the layout.
const exportFlags = {
  'is_current',
  'weight_in_all_plans',
  'is_warmup',
  'warmup_by_user',
};

/// The fields of one entry. [withBin] adds since when it is in the bin; the
/// lists outside the bin have no such field.
Map<String, Object?> exportFields(Columns row, {required bool withBin}) {
  final fields = <String, Object?>{};
  for (final MapEntry(key: column, :value) in row.entries) {
    if (column == '_row' || column == 'value_unit') continue;
    if (column.startsWith('deleted_') && !withBin) continue;
    if (column.endsWith('_utc_ms')) {
      final name = column.substring(0, column.length - '_utc_ms'.length);
      final time = value == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(value as int, isUtc: true);
      fields['${name}_at'] = time == null || PlanExercise.isByFriend(time)
          ? null
          : isoTime(time, row['${name}_offset_min'] as int?);
    } else if (column.endsWith('_offset_min') ||
        // The day of a moment is the first part of its time.
        column.endsWith('_day') &&
            row.containsKey(column.replaceFirst(RegExp(r'_day$'), '_utc_ms'))) {
      continue;
    } else if (exportFlags.contains(column)) {
      fields[column] = value == null ? null : value == 1;
    } else if (column == 'muscles') {
      fields[column] = _muscles(value as String?);
    } else if (row.containsKey('value_unit') && column == 'value') {
      fields['value_${row['value_unit']}'] = value;
    } else {
      fields[column] = value;
    }
  }
  return fields;
}

/// `chest:main,triceps:helping` as a map.
Map<String, String> _muscles(String? joined) => {
  for (final each in joined?.split(',') ?? const <String>[])
    each.substring(0, each.lastIndexOf(':')): each.substring(
      each.lastIndexOf(':') + 1,
    ),
};

/// `2026-12-24T23:50:00.000+01:00`, the clock of the place where it happened;
/// without [offsetMinutes] `2026-12-24T22:50:00.000Z`.
String isoTime(DateTime time, int? offsetMinutes) {
  final utc = DateTime.fromMillisecondsSinceEpoch(
    time.millisecondsSinceEpoch,
    isUtc: true,
  );
  if (offsetMinutes == null) return utc.toIso8601String();
  final there = utc.add(Duration(minutes: offsetMinutes)).toIso8601String();
  final ahead = offsetMinutes.abs();
  return '${there.substring(0, there.length - 1)}'
      '${offsetMinutes < 0 ? '-' : '+'}'
      '${'${ahead ~/ 60}'.padLeft(2, '0')}:${'${ahead % 60}'.padLeft(2, '0')}';
}
