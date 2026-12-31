// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../database.dart';

/// What the user has stored, short enough to compare: whether a backup still
/// holds all of it.
extension type const BackupContent(String text) {
  /// The newest finished workout and cardio entry, by the order they were
  /// stored in, not by the clock.
  String get newest => text.substring(0, text.lastIndexOf(' '));
}

/// The rows of [table] whose change the user would see, in all their columns.
typedef ContentPart = ({String table, String? where});

/// The workout that runs is not in here: it is backed up at its end.
const _running = "(SELECT id FROM workout WHERE state = 'running')";
const _notOfRunning =
    'workout_exercise_id NOT IN '
    '(SELECT id FROM workout_exercise WHERE workout_id = $_running)';
const _own = '(SELECT id FROM exercise WHERE own_name IS NOT NULL)';

const contentParts = <ContentPart>[
  (table: 'exercise', where: 'own_name IS NOT NULL'),
  (table: 'exercise_muscle', where: 'exercise_id IN $_own'),
  (table: 'folder', where: null),
  (table: 'plan', where: null),
  (table: 'plan_exercise', where: null),
  (table: 'plan_set_goal', where: null),
  (table: 'workout', where: "state = 'finished'"),
  (table: 'workout_exercise', where: 'workout_id IS NOT $_running'),
  (table: 'workout_set_goal', where: _notOfRunning),
  (table: 'logged_set', where: _notOfRunning),
  (table: 'cardio_entry', where: null),
  (table: 'body_part', where: null),
  (table: 'measurement', where: null),
  (table: 'progress_test', where: null),
  (table: 'progress_answer', where: null),
  (table: 'careful_with', where: null),
];

/// These say nothing the user would miss: copies made at the start of a
/// workout, the rest that runs, and the backups themselves. Neither are the
/// settings looked at, how the app looks for example. All of them are in every
/// backup all the same.
const notInContent = {'workout_exercise_muscle', 'running_rest', 'backup_run'};

/// So few at a time that nobody has to wait for it, however many there are.
const _rowsAtOnce = 250;

/// Somebody can write between two steps. Then this fits neither what was there
/// before nor what is there after: whoever compares takes it as something new,
/// and hears of the change anyway.
Future<BackupContent> readContent(Reader reader) async {
  final newest = (await reader.sql(
    "SELECT coalesce((SELECT id FROM workout WHERE state = 'finished' "
    "ORDER BY rowid DESC LIMIT 1), '') || ' ' || "
    'coalesce((SELECT id FROM cardio_entry '
    "ORDER BY rowid DESC LIMIT 1), '') AS newest",
  )).single.columns['newest']!;
  final checksum = _Checksum();
  for (final (:table, :where) in contentParts) {
    checksum.add(table);
    // From the table itself, so that no column can be forgotten. `quote` tells
    // apart nothing, 0 and an empty text, and where a text ends.
    final columns = [
      for (final it in await reader.sql('PRAGMA table_info($table)'))
        'quote(${it.columns['name']})',
    ].join(" || ',' || ");
    var last = -1 << 63;
    while (true) {
      final rows = await reader.sql(
        'SELECT rowid AS r, $columns AS row FROM $table WHERE rowid > ? '
        '${where == null ? '' : 'AND ($where) '}'
        'ORDER BY rowid LIMIT $_rowsAtOnce',
        [last],
      );
      for (final row in rows) {
        checksum.add(row.columns['row']! as String);
      }
      if (rows.length < _rowsAtOnce) break;
      last = rows.last.columns['r']! as int;
    }
  }
  return BackupContent('$newest ${checksum.text}');
}

/// FNV-1a with 64 bits, on the signs of all texts in their order. It only finds
/// changes; it keeps nothing secret.
final class _Checksum {
  var _value = 0xcbf29ce484222325;

  void add(String text) {
    var value = _value;
    for (var i = 0; i < text.length; i++) {
      value = (value ^ text.codeUnitAt(i)) * 0x100000001b3;
    }
    _value = (value ^ 0x1e) * 0x100000001b3;
  }

  String get text => _value.toUnsigned(64).toRadixString(16);
}
