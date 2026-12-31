CREATE TABLE exercise (
  id TEXT NOT NULL PRIMARY KEY,
  own_name TEXT CHECK (length(trim(own_name)) > 0),
  kind TEXT NOT NULL CHECK (kind IN ('weight_reps', 'reps', 'seconds')),
  equipment TEXT,
  check_state TEXT CHECK (check_state IN ('checked', 'guess', 'not_checked')),
  deleted_utc_ms INTEGER CHECK (typeof(deleted_utc_ms) IN ('integer', 'null')),
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL),
  CHECK ((own_name IS NULL) = (check_state IS NOT NULL))
);

CREATE TABLE exercise_muscle (
  exercise_id TEXT NOT NULL REFERENCES exercise (id) ON DELETE CASCADE,
  muscle TEXT NOT NULL CHECK (length(trim(muscle)) > 0),
  role TEXT NOT NULL CHECK (role IN ('main', 'helping', 'light')),
  PRIMARY KEY (exercise_id, muscle)
);

CREATE TABLE folder (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL CHECK (length(trim(name)) > 0),
  position INTEGER NOT NULL CHECK (typeof(position) = 'integer' AND position >= 0),
  is_current INTEGER NOT NULL CHECK (is_current IN (0, 1)),
  deleted_utc_ms INTEGER CHECK (typeof(deleted_utc_ms) IN ('integer', 'null')),
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL),
  CHECK (is_current = 0 OR deleted_utc_ms IS NULL)
);

CREATE UNIQUE INDEX folder_only_one_current ON folder (is_current) WHERE is_current = 1;

CREATE TABLE plan (
  id TEXT NOT NULL PRIMARY KEY,
  folder_id TEXT REFERENCES folder (id) ON DELETE SET NULL,
  name TEXT NOT NULL CHECK (length(trim(name)) > 0),
  position INTEGER NOT NULL CHECK (typeof(position) = 'integer' AND position >= 0),
  times_per_week INTEGER NOT NULL CHECK (typeof(times_per_week) = 'integer' AND times_per_week >= 0),
  created_utc_ms INTEGER NOT NULL CHECK (typeof(created_utc_ms) IN ('integer', 'null')),
  archived_utc_ms INTEGER CHECK (typeof(archived_utc_ms) IN ('integer', 'null')),
  deleted_utc_ms INTEGER CHECK (typeof(deleted_utc_ms) IN ('integer', 'null')),
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL)
);

CREATE INDEX plan_by_folder ON plan (folder_id);

CREATE TABLE plan_exercise (
  id TEXT NOT NULL PRIMARY KEY,
  plan_id TEXT NOT NULL REFERENCES plan (id) ON DELETE CASCADE,
  exercise_id TEXT NOT NULL REFERENCES exercise (id) ON DELETE RESTRICT,
  position INTEGER NOT NULL CHECK (typeof(position) = 'integer' AND position >= 0),
  sets INTEGER NOT NULL CHECK (typeof(sets) = 'integer' AND sets >= 1),
  weight_g INTEGER CHECK (weight_g IS NULL OR (typeof(weight_g) = 'integer' AND weight_g >= 0)),
  reps INTEGER CHECK (reps IS NULL OR (typeof(reps) = 'integer' AND reps >= 0)),
  duration_s INTEGER CHECK (duration_s IS NULL OR (typeof(duration_s) = 'integer' AND duration_s >= 0)),
  rest_s INTEGER NOT NULL CHECK (typeof(rest_s) = 'integer' AND rest_s >= 0),
  weight_in_all_plans INTEGER NOT NULL CHECK (weight_in_all_plans IN (0, 1)),
  weight_changed_utc_ms INTEGER CHECK (typeof(weight_changed_utc_ms) IN ('integer', 'null')),
  CHECK (reps IS NULL OR duration_s IS NULL)
);

CREATE INDEX plan_exercise_by_plan ON plan_exercise (plan_id);

CREATE INDEX plan_exercise_by_exercise ON plan_exercise (exercise_id);

CREATE TABLE workout (
  id TEXT NOT NULL PRIMARY KEY,
  plan_id TEXT REFERENCES plan (id) ON DELETE SET NULL,
  folder_id TEXT REFERENCES folder (id) ON DELETE SET NULL,
  plan_name TEXT,
  folder_name TEXT,
  state TEXT NOT NULL CHECK (state IN ('running', 'finished')),
  note TEXT,
  started_utc_ms INTEGER NOT NULL CHECK (typeof(started_utc_ms) IN ('integer', 'null')),
  started_offset_min INTEGER NOT NULL CHECK (typeof(started_offset_min) IN ('integer', 'null')),
  started_day TEXT NOT NULL CHECK (started_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  deleted_utc_ms INTEGER CHECK (typeof(deleted_utc_ms) IN ('integer', 'null')),
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL),
  ended_utc_ms INTEGER CHECK (typeof(ended_utc_ms) IN ('integer', 'null')),
  ended_offset_min INTEGER CHECK (typeof(ended_offset_min) IN ('integer', 'null')),
  ended_day TEXT CHECK (ended_day IS NULL OR ended_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  CHECK ((ended_utc_ms IS NULL) = (ended_offset_min IS NULL)),
  CHECK ((ended_utc_ms IS NULL) = (ended_day IS NULL)),
  CHECK ((state = 'running') = (ended_utc_ms IS NULL)),
  CHECK (state = 'finished' OR deleted_utc_ms IS NULL)
);

CREATE UNIQUE INDEX workout_only_one_running ON workout (state) WHERE state = 'running';

CREATE INDEX workout_by_day ON workout (started_day);

CREATE INDEX workout_by_plan ON workout (plan_id);

CREATE INDEX workout_by_folder ON workout (folder_id);

CREATE TABLE workout_exercise (
  id TEXT NOT NULL PRIMARY KEY,
  workout_id TEXT NOT NULL REFERENCES workout (id) ON DELETE CASCADE,
  exercise_id TEXT REFERENCES exercise (id) ON DELETE SET NULL,
  exercise_name TEXT NOT NULL CHECK (length(trim(exercise_name)) > 0),
  kind TEXT NOT NULL CHECK (kind IN ('weight_reps', 'reps', 'seconds')),
  position INTEGER NOT NULL CHECK (typeof(position) = 'integer' AND position >= 0),
  note TEXT,
  planned_sets INTEGER CHECK (planned_sets IS NULL OR (typeof(planned_sets) = 'integer' AND planned_sets >= 0)),
  planned_weight_g INTEGER CHECK (planned_weight_g IS NULL OR (typeof(planned_weight_g) = 'integer' AND planned_weight_g >= 0)),
  planned_reps INTEGER CHECK (planned_reps IS NULL OR (typeof(planned_reps) = 'integer' AND planned_reps >= 0)),
  planned_duration_s INTEGER CHECK (planned_duration_s IS NULL OR (typeof(planned_duration_s) = 'integer' AND planned_duration_s >= 0)),
  planned_rest_s INTEGER CHECK (planned_rest_s IS NULL OR (typeof(planned_rest_s) = 'integer' AND planned_rest_s >= 0)),
  planned_weight_changed_utc_ms INTEGER CHECK (typeof(planned_weight_changed_utc_ms) IN ('integer', 'null')),
  CHECK ((planned_sets IS NULL) = (planned_rest_s IS NULL)),
  CHECK (planned_sets IS NOT NULL OR (planned_weight_g IS NULL
    AND planned_reps IS NULL AND planned_duration_s IS NULL
    AND planned_weight_changed_utc_ms IS NULL))
);

CREATE INDEX workout_exercise_by_workout ON workout_exercise (workout_id);

CREATE INDEX workout_exercise_by_exercise ON workout_exercise (exercise_id);

CREATE TABLE workout_exercise_muscle (
  workout_exercise_id TEXT NOT NULL
    REFERENCES workout_exercise (id) ON DELETE CASCADE,
  muscle TEXT NOT NULL CHECK (length(trim(muscle)) > 0),
  role TEXT NOT NULL CHECK (role IN ('main', 'helping', 'light')),
  PRIMARY KEY (workout_exercise_id, muscle)
);

CREATE TABLE logged_set (
  id TEXT NOT NULL PRIMARY KEY,
  workout_exercise_id TEXT NOT NULL
    REFERENCES workout_exercise (id) ON DELETE CASCADE,
  position INTEGER NOT NULL CHECK (typeof(position) = 'integer' AND position >= 1),
  weight_g INTEGER CHECK (weight_g IS NULL OR (typeof(weight_g) = 'integer' AND weight_g >= 0)),
  reps INTEGER CHECK (reps IS NULL OR (typeof(reps) = 'integer' AND reps >= 0)),
  duration_s INTEGER CHECK (duration_s IS NULL OR (typeof(duration_s) = 'integer' AND duration_s >= 0)),
  is_warmup INTEGER NOT NULL CHECK (is_warmup IN (0, 1)),
  warmup_by_user INTEGER CHECK (warmup_by_user IS NULL OR warmup_by_user IN (0, 1)),
  note TEXT,
  logged_from TEXT NOT NULL CHECK (length(trim(logged_from)) > 0),
  logged_utc_ms INTEGER NOT NULL CHECK (typeof(logged_utc_ms) IN ('integer', 'null')),
  logged_offset_min INTEGER NOT NULL CHECK (typeof(logged_offset_min) IN ('integer', 'null')),
  logged_day TEXT NOT NULL CHECK (logged_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  deleted_utc_ms INTEGER CHECK (typeof(deleted_utc_ms) IN ('integer', 'null')),
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL),
  CHECK ((reps IS NULL) <> (duration_s IS NULL))
);

CREATE UNIQUE INDEX logged_set_place ON logged_set (workout_exercise_id, position) WHERE deleted_utc_ms IS NULL;

CREATE INDEX logged_set_by_exercise ON logged_set (workout_exercise_id);

CREATE TABLE running_rest (
  workout_id TEXT NOT NULL PRIMARY KEY
    REFERENCES workout (id) ON DELETE CASCADE,
  logged_set_id TEXT NOT NULL REFERENCES logged_set (id) ON DELETE CASCADE,
  started_utc_ms INTEGER NOT NULL CHECK (typeof(started_utc_ms) IN ('integer', 'null')),
  ends_utc_ms INTEGER NOT NULL CHECK (typeof(ends_utc_ms) IN ('integer', 'null'))
);

CREATE INDEX running_rest_by_set ON running_rest (logged_set_id);

CREATE TABLE cardio_entry (
  id TEXT NOT NULL PRIMARY KEY,
  activity TEXT NOT NULL CHECK (length(trim(activity)) > 0),
  duration_s INTEGER NOT NULL CHECK (typeof(duration_s) = 'integer' AND duration_s >= 0),
  distance_m INTEGER CHECK (distance_m IS NULL OR (typeof(distance_m) = 'integer' AND distance_m >= 0)),
  note TEXT,
  done_utc_ms INTEGER NOT NULL CHECK (typeof(done_utc_ms) IN ('integer', 'null')),
  done_offset_min INTEGER NOT NULL CHECK (typeof(done_offset_min) IN ('integer', 'null')),
  done_day TEXT NOT NULL CHECK (done_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  deleted_utc_ms INTEGER CHECK (typeof(deleted_utc_ms) IN ('integer', 'null')),
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL)
);

CREATE INDEX cardio_entry_by_day ON cardio_entry (done_day);

CREATE TABLE body_part (
  id TEXT NOT NULL PRIMARY KEY,
  own_name TEXT CHECK (length(trim(own_name)) > 0),
  unit TEXT NOT NULL CHECK (unit IN ('g', 'mm', 'hundredth_percent')),
  position INTEGER NOT NULL CHECK (typeof(position) = 'integer' AND position >= 0),
  deleted_utc_ms INTEGER CHECK (typeof(deleted_utc_ms) IN ('integer', 'null')),
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL)
);

CREATE TABLE measurement (
  id TEXT NOT NULL PRIMARY KEY,
  body_part_id TEXT NOT NULL REFERENCES body_part (id) ON DELETE RESTRICT,
  value INTEGER NOT NULL CHECK (typeof(value) = 'integer' AND value >= 0),
  measured_utc_ms INTEGER NOT NULL CHECK (typeof(measured_utc_ms) IN ('integer', 'null')),
  measured_offset_min INTEGER NOT NULL CHECK (typeof(measured_offset_min) IN ('integer', 'null')),
  measured_day TEXT NOT NULL CHECK (measured_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  deleted_utc_ms INTEGER CHECK (typeof(deleted_utc_ms) IN ('integer', 'null')),
  deleted_with TEXT CHECK (deleted_with IS NULL OR deleted_utc_ms IS NOT NULL)
);

CREATE INDEX measurement_by_part ON measurement (body_part_id, measured_utc_ms);

CREATE TABLE progress_test (
  id TEXT NOT NULL PRIMARY KEY,
  exercise_id TEXT NOT NULL REFERENCES exercise (id) ON DELETE CASCADE,
  plan_exercise_id TEXT REFERENCES plan_exercise (id) ON DELETE SET NULL,
  change TEXT NOT NULL CHECK (length(trim(change)) > 0),
  sets_before INTEGER CHECK (sets_before IS NULL OR (typeof(sets_before) = 'integer' AND sets_before >= 0)),
  weight_before_g INTEGER CHECK (weight_before_g IS NULL OR (typeof(weight_before_g) = 'integer' AND weight_before_g >= 0)),
  reps_before INTEGER CHECK (reps_before IS NULL OR (typeof(reps_before) = 'integer' AND reps_before >= 0)),
  duration_before_s INTEGER CHECK (duration_before_s IS NULL OR (typeof(duration_before_s) = 'integer' AND duration_before_s >= 0)),
  sets_after INTEGER CHECK (sets_after IS NULL OR (typeof(sets_after) = 'integer' AND sets_after >= 0)),
  weight_after_g INTEGER CHECK (weight_after_g IS NULL OR (typeof(weight_after_g) = 'integer' AND weight_after_g >= 0)),
  reps_after INTEGER CHECK (reps_after IS NULL OR (typeof(reps_after) = 'integer' AND reps_after >= 0)),
  duration_after_s INTEGER CHECK (duration_after_s IS NULL OR (typeof(duration_after_s) = 'integer' AND duration_after_s >= 0)),
  ends_day TEXT NOT NULL CHECK (ends_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  result TEXT,
  decision TEXT,
  started_utc_ms INTEGER NOT NULL CHECK (typeof(started_utc_ms) IN ('integer', 'null')),
  started_offset_min INTEGER NOT NULL CHECK (typeof(started_offset_min) IN ('integer', 'null')),
  started_day TEXT NOT NULL CHECK (started_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  ended_utc_ms INTEGER CHECK (typeof(ended_utc_ms) IN ('integer', 'null')),
  ended_offset_min INTEGER CHECK (typeof(ended_offset_min) IN ('integer', 'null')),
  ended_day TEXT CHECK (ended_day IS NULL OR ended_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  CHECK ((ended_utc_ms IS NULL) = (ended_offset_min IS NULL)),
  CHECK ((ended_utc_ms IS NULL) = (ended_day IS NULL))
);

CREATE INDEX progress_test_by_exercise ON progress_test (exercise_id);

CREATE INDEX progress_test_by_plan_exercise ON progress_test (plan_exercise_id);

CREATE TABLE progress_answer (
  id TEXT NOT NULL PRIMARY KEY,
  exercise_id TEXT REFERENCES exercise (id) ON DELETE CASCADE,
  muscle TEXT CHECK (length(trim(muscle)) > 0),
  question TEXT NOT NULL CHECK (length(trim(question)) > 0),
  answer TEXT,
  ask_again_day TEXT CHECK (ask_again_day IS NULL OR ask_again_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  asked_utc_ms INTEGER NOT NULL CHECK (typeof(asked_utc_ms) IN ('integer', 'null')),
  asked_offset_min INTEGER NOT NULL CHECK (typeof(asked_offset_min) IN ('integer', 'null')),
  asked_day TEXT NOT NULL CHECK (asked_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  CHECK ((exercise_id IS NULL) <> (muscle IS NULL))
);

CREATE INDEX progress_answer_by_exercise ON progress_answer (exercise_id);

CREATE TABLE careful_with (
  id TEXT NOT NULL PRIMARY KEY,
  region TEXT NOT NULL CHECK (length(trim(region)) > 0),
  since_day TEXT NOT NULL CHECK (since_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
  until_day TEXT CHECK (until_day IS NULL OR until_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]')
);

CREATE TABLE setting (
  key TEXT NOT NULL PRIMARY KEY,
  value_json TEXT NOT NULL
);

CREATE TABLE backup_run (
  id TEXT NOT NULL PRIMARY KEY,
  place TEXT NOT NULL CHECK (length(trim(place)) > 0),
  failure TEXT,
  finished_utc_ms INTEGER NOT NULL CHECK (typeof(finished_utc_ms) IN ('integer', 'null')),
  finished_offset_min INTEGER NOT NULL CHECK (typeof(finished_offset_min) IN ('integer', 'null')),
  finished_day TEXT NOT NULL CHECK (finished_day GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]')
);

CREATE TABLE plan_set_goal (
  plan_exercise_id TEXT NOT NULL REFERENCES plan_exercise (id) ON DELETE CASCADE,
  position INTEGER NOT NULL
    CHECK (typeof(position) = 'integer' AND position >= 1),
  weight_g INTEGER CHECK (weight_g IS NULL OR (typeof(weight_g) = 'integer' AND weight_g >= 0)),
  reps INTEGER CHECK (reps IS NULL OR (typeof(reps) = 'integer' AND reps >= 0)),
  duration_s INTEGER CHECK (duration_s IS NULL OR (typeof(duration_s) = 'integer' AND duration_s >= 0)),
  PRIMARY KEY (plan_exercise_id, position),
  CHECK (reps IS NULL OR duration_s IS NULL)
);

CREATE TABLE workout_set_goal (
  workout_exercise_id TEXT NOT NULL REFERENCES workout_exercise (id) ON DELETE CASCADE,
  position INTEGER NOT NULL
    CHECK (typeof(position) = 'integer' AND position >= 1),
  weight_g INTEGER CHECK (weight_g IS NULL OR (typeof(weight_g) = 'integer' AND weight_g >= 0)),
  reps INTEGER CHECK (reps IS NULL OR (typeof(reps) = 'integer' AND reps >= 0)),
  duration_s INTEGER CHECK (duration_s IS NULL OR (typeof(duration_s) = 'integer' AND duration_s >= 0)),
  PRIMARY KEY (workout_exercise_id, position),
  CHECK (reps IS NULL OR duration_s IS NULL)
);
