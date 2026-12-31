// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Version 2 of the layout: a goal for each set (D-059). It only adds two
/// tables; no row that is there is changed. Frozen once a person has used a
/// build with it, see `layout.dart`.
library;

import 'package:sqflite/sqlite_api.dart';

Future<void> updateToVersion2(Transaction transaction) async {
  await transaction.execute(
    _goals('plan_set_goal', owner: 'plan_exercise', key: 'plan_exercise_id'),
  );
  await transaction.execute(
    _goals(
      'workout_set_goal',
      owner: 'workout_exercise',
      key: 'workout_exercise_id',
    ),
  );
}

String _wholeOrNull(String column) =>
    "CHECK ($column IS NULL OR (typeof($column) = 'integer' AND $column >= 0))";

String _goals(String name, {required String owner, required String key}) =>
    '''
CREATE TABLE $name (
  $key TEXT NOT NULL REFERENCES $owner (id) ON DELETE CASCADE,
  position INTEGER NOT NULL
    CHECK (typeof(position) = 'integer' AND position >= 1),
  weight_g INTEGER ${_wholeOrNull('weight_g')},
  reps INTEGER ${_wholeOrNull('reps')},
  duration_s INTEGER ${_wholeOrNull('duration_s')},
  PRIMARY KEY ($key, position),
  CHECK (reps IS NULL OR duration_s IS NULL)
)''';
