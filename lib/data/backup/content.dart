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

/// The columns of [table] that can change what the user sees. Numbers are
/// added up by SQLite, so that many years of sets take no time; words are read
/// whole, there are few of them.
typedef ContentPart = ({
  String table,
  String? where,
  List<String> numbers,
  List<String> words,
});

/// The workout that runs is not in here: it is backed up at its end.
const _running = "(SELECT id FROM workout WHERE state = 'running')";
const _own = '(SELECT id FROM exercise WHERE own_name IS NOT NULL)';

const contentParts = <ContentPart>[
  (
    table: 'exercise',
    where: 'own_name IS NOT NULL',
    numbers: ['deleted_utc_ms'],
    words: ['own_name', 'kind', 'equipment'],
  ),
  (
    table: 'exercise_muscle',
    where: 'exercise_id IN $_own',
    numbers: [],
    words: ['exercise_id', 'muscle', 'role'],
  ),
  (
    table: 'folder',
    where: null,
    numbers: ['position', 'is_current', 'deleted_utc_ms'],
    words: ['name'],
  ),
  (
    table: 'plan',
    where: null,
    numbers: [
      'position',
      'times_per_week',
      'archived_utc_ms',
      'deleted_utc_ms',
    ],
    words: ['folder_id', 'name'],
  ),
  (
    table: 'plan_exercise',
    where: null,
    numbers: [
      'position',
      'sets',
      'weight_g',
      'reps',
      'duration_s',
      'rest_s',
      'weight_in_all_plans',
    ],
    words: ['plan_id', 'exercise_id'],
  ),
  (
    table: 'workout',
    where: "state = 'finished'",
    numbers: ['started_utc_ms', 'ended_utc_ms', 'deleted_utc_ms'],
    words: ['note'],
  ),
  (
    table: 'workout_exercise',
    where: 'workout_id IS NOT $_running',
    numbers: ['position'],
    words: ['note'],
  ),
  (
    table: 'logged_set',
    where:
        'workout_exercise_id NOT IN '
        '(SELECT id FROM workout_exercise WHERE workout_id = $_running)',
    numbers: [
      'position',
      'weight_g',
      'reps',
      'duration_s',
      'is_warmup',
      'warmup_by_user',
      'logged_utc_ms',
      'deleted_utc_ms',
    ],
    words: ['note'],
  ),
  (
    table: 'cardio_entry',
    where: null,
    numbers: ['duration_s', 'distance_m', 'done_utc_ms', 'deleted_utc_ms'],
    words: ['activity', 'note'],
  ),
  (
    table: 'body_part',
    where: null,
    numbers: ['position', 'deleted_utc_ms'],
    words: ['own_name', 'unit'],
  ),
  (
    table: 'measurement',
    where: null,
    numbers: ['value', 'measured_utc_ms', 'deleted_utc_ms'],
    words: ['body_part_id'],
  ),
  (
    table: 'progress_test',
    where: null,
    numbers: [
      'sets_after',
      'weight_after_g',
      'reps_after',
      'duration_after_s',
      'started_utc_ms',
      'ended_utc_ms',
    ],
    words: ['change', 'ends_day', 'result', 'decision'],
  ),
  (
    table: 'progress_answer',
    where: null,
    numbers: ['asked_utc_ms'],
    words: ['question', 'answer', 'ask_again_day'],
  ),
  (
    table: 'careful_with',
    where: null,
    numbers: [],
    words: ['region', 'since_day', 'until_day'],
  ),
];

/// These say nothing the user would miss: copies made at the start of a
/// workout, the rest that runs, and the backups themselves. Neither are the
/// settings looked at, how the app looks for example. All of them are in every
/// backup all the same.
const notInContent = {'workout_exercise_muscle', 'running_rest', 'backup_run'};

Future<BackupContent> readContent(Reader reader) async {
  final newest = (await reader.sql(
    "SELECT coalesce((SELECT id FROM workout WHERE state = 'finished' "
    "ORDER BY rowid DESC LIMIT 1), '') || ' ' || "
    'coalesce((SELECT id FROM cardio_entry '
    "ORDER BY rowid DESC LIMIT 1), '') AS newest",
  )).single.columns['newest']!;
  final sum = _Sum();
  for (final (:table, :where, :numbers, :words) in contentParts) {
    final from = 'FROM $table${where == null ? '' : ' WHERE $where'}';
    // Each number counts by its row, so that two that change places are seen.
    // Small enough factors that no sum gets too big for SQLite.
    final sums = (await reader.sql(
      'SELECT ${['count(*) AS n', 'coalesce(sum(rowid % 1000003), 0) AS r', for (final (index, it) in numbers.indexed) 'coalesce(sum(($it % 999999937 + 1) * (rowid % 9973 + 1)), 0) AS c$index'].join(', ')} $from',
    )).single.columns;
    sum.add([table, ...sums.values].join(' '));
    if (words.isEmpty) continue;
    final all = "coalesce(${words.join(", '') || char(31) || coalesce(")}, '')";
    final rows = await reader.sql(
      'SELECT rowid AS r, $all AS words $from '
      '${where == null ? 'WHERE' : 'AND'} '
      'coalesce(${[...words, 'NULL'].join(', ')}) IS NOT NULL ORDER BY rowid',
    );
    for (final row in rows) {
      sum.add('${row.columns['r']} ${row.columns['words']}');
    }
  }
  return BackupContent('$newest ${sum.text}');
}

/// Only finds changes; it keeps nothing secret.
final class _Sum {
  // FNV-1a with 64 bits, on the signs of the text.
  var _value = 0xcbf29ce484222325;

  void add(String text) {
    for (final sign in text.codeUnits) {
      _value = (_value ^ sign) * 0x100000001b3;
    }
    _value = (_value ^ 0x1e) * 0x100000001b3;
  }

  String get text => _value.toUnsigned(64).toRadixString(16);
}
