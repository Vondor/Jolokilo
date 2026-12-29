// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Version 1 of the layout. Frozen once a person has used a build with it:
/// this file is never changed after that, see `layout.dart`.
///
/// Android 7 brings SQLite 3.9. Not available there: upsert, RETURNING, STRICT
/// tables, window functions, renaming a column.
library;

import 'package:sqflite/sqlite_api.dart';

Future<void> createVersion1(Transaction transaction) async {
  for (final statement in _statements) {
    await transaction.execute(statement);
  }
}

// Checks for one column. SQLite would store 82.5 in an INTEGER column without
// a word, so every number column insists on whole numbers.

const _day = "GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'";

String _whole(String column, {int from = 0}) =>
    "CHECK (typeof($column) = 'integer' AND $column >= $from)";

String _wholeOrNull(String column) =>
    "CHECK ($column IS NULL OR (typeof($column) = 'integer' AND $column >= 0))";

/// Milliseconds since 1970; earlier times are negative.
String _instant(String column) =>
    "CHECK (typeof($column) IN ('integer', 'null'))";

String _flag(String column) => 'CHECK ($column IN (0, 1))';

String _notBlank(String column) => 'CHECK (length(trim($column)) > 0)';

/// Three columns: the instant, the offset of the place and the day there.
String _moment(String name) =>
    '''
${name}_utc_ms INTEGER NOT NULL ${_instant('${name}_utc_ms')},
  ${name}_offset_min INTEGER NOT NULL ${_instant('${name}_offset_min')},
  ${name}_day TEXT NOT NULL CHECK (${name}_day $_day)''';

/// The same three, all of them or none. Goes last in a table.
String _momentOrNull(String name) =>
    '''
${name}_utc_ms INTEGER ${_instant('${name}_utc_ms')},
  ${name}_offset_min INTEGER ${_instant('${name}_offset_min')},
  ${name}_day TEXT CHECK (${name}_day IS NULL OR ${name}_day $_day),
  CHECK ((${name}_utc_ms IS NULL) = (${name}_offset_min IS NULL)),
  CHECK ((${name}_utc_ms IS NULL) = (${name}_day IS NULL))''';

final _bin =
    '''
deleted_utc_ms INTEGER ${_instant('deleted_utc_ms')},
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL)''';

const _kinds = "('weight_reps', 'reps', 'seconds')";
const _roles = "('main', 'helping', 'light')";

final _statements = [
  // Exercises
  '''
CREATE TABLE exercise (
  id TEXT NOT NULL PRIMARY KEY,
  own_name TEXT ${_notBlank('own_name')},
  kind TEXT NOT NULL CHECK (kind IN $_kinds),
  equipment TEXT,
  check_state TEXT CHECK (check_state IN ('checked', 'guess', 'not_checked')),
  $_bin,
  CHECK ((own_name IS NULL) = (check_state IS NOT NULL))
)''',
  '''
CREATE TABLE exercise_muscle (
  exercise_id TEXT NOT NULL REFERENCES exercise (id) ON DELETE CASCADE,
  muscle TEXT NOT NULL ${_notBlank('muscle')},
  role TEXT NOT NULL CHECK (role IN $_roles),
  PRIMARY KEY (exercise_id, muscle)
)''',

  // Plans
  '''
CREATE TABLE folder (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL ${_notBlank('name')},
  position INTEGER NOT NULL ${_whole('position')},
  is_current INTEGER NOT NULL ${_flag('is_current')},
  $_bin,
  CHECK (is_current = 0 OR deleted_utc_ms IS NULL)
)''',
  'CREATE UNIQUE INDEX folder_only_one_current ON folder (is_current) '
      'WHERE is_current = 1',
  '''
CREATE TABLE plan (
  id TEXT NOT NULL PRIMARY KEY,
  folder_id TEXT REFERENCES folder (id) ON DELETE SET NULL,
  name TEXT NOT NULL ${_notBlank('name')},
  position INTEGER NOT NULL ${_whole('position')},
  times_per_week INTEGER NOT NULL ${_whole('times_per_week')},
  created_utc_ms INTEGER NOT NULL ${_instant('created_utc_ms')},
  archived_utc_ms INTEGER ${_instant('archived_utc_ms')},
  $_bin
)''',
  'CREATE INDEX plan_by_folder ON plan (folder_id)',
  '''
CREATE TABLE plan_exercise (
  id TEXT NOT NULL PRIMARY KEY,
  plan_id TEXT NOT NULL REFERENCES plan (id) ON DELETE CASCADE,
  exercise_id TEXT NOT NULL REFERENCES exercise (id) ON DELETE RESTRICT,
  position INTEGER NOT NULL ${_whole('position')},
  sets INTEGER NOT NULL ${_whole('sets', from: 1)},
  weight_g INTEGER ${_wholeOrNull('weight_g')},
  reps INTEGER ${_wholeOrNull('reps')},
  duration_s INTEGER ${_wholeOrNull('duration_s')},
  rest_s INTEGER NOT NULL ${_whole('rest_s')},
  weight_in_all_plans INTEGER NOT NULL ${_flag('weight_in_all_plans')},
  weight_changed_utc_ms INTEGER ${_instant('weight_changed_utc_ms')},
  CHECK (reps IS NULL OR duration_s IS NULL)
)''',
  'CREATE INDEX plan_exercise_by_plan ON plan_exercise (plan_id)',
  'CREATE INDEX plan_exercise_by_exercise ON plan_exercise (exercise_id)',

  // Workouts
  '''
CREATE TABLE workout (
  id TEXT NOT NULL PRIMARY KEY,
  plan_id TEXT REFERENCES plan (id) ON DELETE SET NULL,
  folder_id TEXT REFERENCES folder (id) ON DELETE SET NULL,
  plan_name TEXT,
  folder_name TEXT,
  state TEXT NOT NULL CHECK (state IN ('running', 'finished')),
  note TEXT,
  ${_moment('started')},
  $_bin,
  ${_momentOrNull('ended')},
  CHECK ((state = 'running') = (ended_utc_ms IS NULL)),
  CHECK (state = 'finished' OR deleted_utc_ms IS NULL)
)''',
  'CREATE UNIQUE INDEX workout_only_one_running ON workout (state) '
      "WHERE state = 'running'",
  'CREATE INDEX workout_by_day ON workout (started_day)',
  'CREATE INDEX workout_by_plan ON workout (plan_id)',
  'CREATE INDEX workout_by_folder ON workout (folder_id)',
  '''
CREATE TABLE workout_exercise (
  id TEXT NOT NULL PRIMARY KEY,
  workout_id TEXT NOT NULL REFERENCES workout (id) ON DELETE CASCADE,
  exercise_id TEXT REFERENCES exercise (id) ON DELETE SET NULL,
  exercise_name TEXT NOT NULL ${_notBlank('exercise_name')},
  kind TEXT NOT NULL CHECK (kind IN $_kinds),
  position INTEGER NOT NULL ${_whole('position')},
  note TEXT,
  planned_sets INTEGER ${_wholeOrNull('planned_sets')},
  planned_weight_g INTEGER ${_wholeOrNull('planned_weight_g')},
  planned_reps INTEGER ${_wholeOrNull('planned_reps')},
  planned_duration_s INTEGER ${_wholeOrNull('planned_duration_s')},
  planned_rest_s INTEGER ${_wholeOrNull('planned_rest_s')},
  planned_weight_changed_utc_ms INTEGER ${_instant('planned_weight_changed_utc_ms')},
  CHECK ((planned_sets IS NULL) = (planned_rest_s IS NULL)),
  CHECK (planned_sets IS NOT NULL OR (planned_weight_g IS NULL
    AND planned_reps IS NULL AND planned_duration_s IS NULL
    AND planned_weight_changed_utc_ms IS NULL))
)''',
  'CREATE INDEX workout_exercise_by_workout ON workout_exercise (workout_id)',
  'CREATE INDEX workout_exercise_by_exercise ON workout_exercise (exercise_id)',
  '''
CREATE TABLE workout_exercise_muscle (
  workout_exercise_id TEXT NOT NULL
    REFERENCES workout_exercise (id) ON DELETE CASCADE,
  muscle TEXT NOT NULL ${_notBlank('muscle')},
  role TEXT NOT NULL CHECK (role IN $_roles),
  PRIMARY KEY (workout_exercise_id, muscle)
)''',
  '''
CREATE TABLE logged_set (
  id TEXT NOT NULL PRIMARY KEY,
  workout_exercise_id TEXT NOT NULL
    REFERENCES workout_exercise (id) ON DELETE CASCADE,
  position INTEGER NOT NULL ${_whole('position', from: 1)},
  weight_g INTEGER ${_wholeOrNull('weight_g')},
  reps INTEGER ${_wholeOrNull('reps')},
  duration_s INTEGER ${_wholeOrNull('duration_s')},
  is_warmup INTEGER NOT NULL ${_flag('is_warmup')},
  warmup_by_user INTEGER CHECK (warmup_by_user IS NULL OR warmup_by_user IN (0, 1)),
  note TEXT,
  logged_from TEXT NOT NULL ${_notBlank('logged_from')},
  ${_moment('logged')},
  $_bin,
  CHECK ((reps IS NULL) <> (duration_s IS NULL))
)''',
  // The same set logged twice, by the button and by the notification, is
  // stored once. A set in the bin gives its place free.
  'CREATE UNIQUE INDEX logged_set_place ON logged_set '
      '(workout_exercise_id, position) WHERE deleted_utc_ms IS NULL',
  'CREATE INDEX logged_set_by_exercise ON logged_set (workout_exercise_id)',
  '''
CREATE TABLE running_rest (
  workout_id TEXT NOT NULL PRIMARY KEY
    REFERENCES workout (id) ON DELETE CASCADE,
  logged_set_id TEXT NOT NULL REFERENCES logged_set (id) ON DELETE CASCADE,
  started_utc_ms INTEGER NOT NULL ${_instant('started_utc_ms')},
  ends_utc_ms INTEGER NOT NULL ${_instant('ends_utc_ms')}
)''',
  'CREATE INDEX running_rest_by_set ON running_rest (logged_set_id)',
  '''
CREATE TABLE cardio_entry (
  id TEXT NOT NULL PRIMARY KEY,
  activity TEXT NOT NULL ${_notBlank('activity')},
  duration_s INTEGER NOT NULL ${_whole('duration_s')},
  distance_m INTEGER ${_wholeOrNull('distance_m')},
  note TEXT,
  ${_moment('done')},
  $_bin
)''',
  'CREATE INDEX cardio_entry_by_day ON cardio_entry (done_day)',

  // Body data
  '''
CREATE TABLE body_part (
  id TEXT NOT NULL PRIMARY KEY,
  own_name TEXT ${_notBlank('own_name')},
  unit TEXT NOT NULL CHECK (unit IN ('g', 'mm', 'hundredth_percent')),
  position INTEGER NOT NULL ${_whole('position')},
  $_bin
)''',
  '''
CREATE TABLE measurement (
  id TEXT NOT NULL PRIMARY KEY,
  body_part_id TEXT NOT NULL REFERENCES body_part (id) ON DELETE RESTRICT,
  value INTEGER NOT NULL ${_whole('value')},
  ${_moment('measured')},
  $_bin
)''',
  'CREATE INDEX measurement_by_part ON measurement (body_part_id, measured_utc_ms)',

  // Progress check
  '''
CREATE TABLE progress_test (
  id TEXT NOT NULL PRIMARY KEY,
  exercise_id TEXT NOT NULL REFERENCES exercise (id) ON DELETE CASCADE,
  plan_exercise_id TEXT REFERENCES plan_exercise (id) ON DELETE SET NULL,
  change TEXT NOT NULL ${_notBlank('change')},
  sets_before INTEGER ${_wholeOrNull('sets_before')},
  weight_before_g INTEGER ${_wholeOrNull('weight_before_g')},
  reps_before INTEGER ${_wholeOrNull('reps_before')},
  duration_before_s INTEGER ${_wholeOrNull('duration_before_s')},
  sets_after INTEGER ${_wholeOrNull('sets_after')},
  weight_after_g INTEGER ${_wholeOrNull('weight_after_g')},
  reps_after INTEGER ${_wholeOrNull('reps_after')},
  duration_after_s INTEGER ${_wholeOrNull('duration_after_s')},
  ends_day TEXT NOT NULL CHECK (ends_day $_day),
  result TEXT,
  decision TEXT,
  ${_moment('started')},
  ${_momentOrNull('ended')}
)''',
  'CREATE INDEX progress_test_by_exercise ON progress_test (exercise_id)',
  'CREATE INDEX progress_test_by_plan_exercise ON progress_test (plan_exercise_id)',
  '''
CREATE TABLE progress_answer (
  id TEXT NOT NULL PRIMARY KEY,
  exercise_id TEXT REFERENCES exercise (id) ON DELETE CASCADE,
  muscle TEXT ${_notBlank('muscle')},
  question TEXT NOT NULL ${_notBlank('question')},
  answer TEXT,
  ask_again_day TEXT CHECK (ask_again_day IS NULL OR ask_again_day $_day),
  ${_moment('asked')},
  CHECK ((exercise_id IS NULL) <> (muscle IS NULL))
)''',
  'CREATE INDEX progress_answer_by_exercise ON progress_answer (exercise_id)',
  '''
CREATE TABLE careful_with (
  id TEXT NOT NULL PRIMARY KEY,
  region TEXT NOT NULL ${_notBlank('region')},
  since_day TEXT NOT NULL CHECK (since_day $_day),
  until_day TEXT CHECK (until_day IS NULL OR until_day $_day)
)''',

  // The app itself
  '''
CREATE TABLE setting (
  key TEXT NOT NULL PRIMARY KEY,
  value_json TEXT NOT NULL
)''',
  '''
CREATE TABLE backup_run (
  id TEXT NOT NULL PRIMARY KEY,
  place TEXT NOT NULL ${_notBlank('place')},
  failure TEXT,
  ${_moment('finished')}
)''',
];
