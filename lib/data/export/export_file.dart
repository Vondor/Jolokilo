// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import '../bin/bin_store.dart';
import '../columns.dart';
import '../database.dart';
import '../database_problem.dart';
import '../exercises/exercise_list.dart';
import 'export_lists.dart';

/// The version of the file's format, described in `docs/EXPORT_FORMAT.md`. A
/// program that knows a version can read every file of it: something new is
/// only added; anything else needs the next number.
const exportFormatVersion = 1;

/// What the screen says about the file. What is in the bin does not count.
final class ExportCounts {
  const ExportCounts({
    required this.plans,
    required this.workouts,
    required this.firstWorkoutDay,
    required this.measurements,
  });

  final int plans;

  /// With cardio, as in the list of past workouts. In the file they are apart.
  final int workouts;

  /// `2023-03-14`, or null without a workout and cardio.
  final String? firstWorkoutDay;
  final int measurements;
}

/// What would be in the file now.
Future<ExportCounts> countForExport(Reader reader) async =>
    _counts(reader, await _countLists(reader));

/// Writes everything the user stored into [file] as JSON and returns what is
/// in it. Throws if anything is missing in the end; then [file] is useless.
///
/// It reads on a connection that can't write, so that a damaged database stays
/// as it is, and first looks at all pages: a file with only a part of the
/// training must not look like a good one. Then it throws a
/// [DatabaseProblem], or what SQLite says.
///
/// Everything is from one moment, so a set logged meanwhile is either
/// in the file with all that belongs to it or not at all. Whoever logs it
/// waits until the reading is done, at most a few seconds after many years of
/// training. Rows are read and written a few at a time, so that the screen
/// keeps moving and memory stays small.
Future<ExportCounts> writeExport(
  JolokiloDatabase database, {
  required File file,
  required ExerciseList exercises,

  /// The language of the names of the app's own exercises: `de`, `en`, `pl`.
  required String language,
  required DateTime now,
}) => database.readTogetherBeside((reader) async {
  final answer = (await reader.sql('PRAGMA quick_check(1)'))
      .firstOrNull
      ?.columns
      .values
      .firstOrNull;
  if (answer != 'ok') {
    throw DatabaseProblem(DatabaseProblemKind.damaged, answer);
  }
  // Inside, because this may run a second time and then starts a new file.
  // Waiting for this file is safe here: it needs nothing from the database.
  final output = await file.open(mode: FileMode.write);
  try {
    final json = _Writer(output);
    final counts = await _countLists(reader);
    await json.write('{\n');
    await json.field('format', 'jolokilo-export');
    await json.field('format_version', exportFormatVersion);
    await json.field('exported_at', isoTime(now, now.timeZoneOffset.inMinutes));
    await json.field('language', language);
    await json.field('counts', counts);
    for (final list in exportLists) {
      final written = await json.list(
        reader,
        list,
        inBin: false,
        exercises: exercises,
        language: language,
      );
      // Never seen; but a file that says less than it holds must not count as
      // a good one.
      if (written != counts[list.name]) {
        throw StateError('${list.name}: $written of ${counts[list.name]}');
      }
    }
    await json.write('  "bin": {\n');
    for (final list in exportLists.where((it) => it.hidden != null)) {
      await json.list(
        reader,
        list,
        inBin: true,
        exercises: exercises,
        language: language,
        indent: '    ',
        last: list == _lastWithBin,
      );
    }
    await json.write('  },\n');
    await json.field('settings', await _settings(reader), last: true);
    await json.write('}\n');
    await output.flush();
    if (await output.length() != json.length) {
      throw FileSystemException('Cut off', file.path);
    }
    return await _counts(reader, counts);
  } finally {
    await output.close();
  }
});

final _lastWithBin = exportLists.lastWhere((it) => it.hidden != null);

Future<Map<String, int>> _countLists(Reader reader) async => {
  for (final list in exportLists)
    list.name:
        (await reader.sql(
              'SELECT count(*) AS n FROM ${list.table} t '
              'WHERE NOT ${list.hidden ?? '0'}',
            )).single.columns['n']!
            as int,
};

Future<ExportCounts> _counts(Reader reader, Map<String, int> lists) async =>
    ExportCounts(
      plans: lists['plans']!,
      workouts: lists['workouts']! + lists['cardio']!,
      firstWorkoutDay:
          (await reader.sql(
                'SELECT min(day) AS day FROM ('
                'SELECT started_day AS day, deleted_utc_ms FROM workout '
                'UNION ALL SELECT done_day, deleted_utc_ms FROM cardio_entry) '
                'WHERE deleted_utc_ms IS NULL',
              )).single.columns['day']
              as String?,
      measurements: lists['measurements']!,
    );

Future<Map<String, Object?>> _settings(Reader reader) async => {
  for (final Row(:columns) in await reader.sql(
    // How long things have been in the bin is no setting of the user, and the
    // bin stands apart.
    'SELECT key, value_json FROM setting WHERE key <> ? ORDER BY key',
    [binSetting],
  ))
    columns['key']! as String: _decoded(columns['value_json']! as String),
};

/// A setting that can't be read is no reason to keep the training back.
Object? _decoded(String json) {
  try {
    return jsonDecode(json);
  } on FormatException {
    return json;
  }
}

final class _Writer {
  _Writer(this._output);

  /// Small enough that no picture of the screen comes late.
  static const _rowsAtOnce = 250;

  final RandomAccessFile _output;
  var length = 0;

  Future<void> write(String text) async {
    final bytes = utf8.encode(text);
    length += bytes.length;
    await _output.writeFrom(bytes);
  }

  Future<void> field(String name, Object? value, {bool last = false}) =>
      write('  ${jsonEncode(name)}: ${jsonEncode(value)}${last ? '' : ','}\n');

  /// One row per line. Returns how many there were.
  Future<int> list(
    Reader reader,
    ExportList list, {
    required bool inBin,
    required ExerciseList exercises,
    required String language,
    String indent = '  ',
    bool last = false,
  }) async {
    await write('$indent${jsonEncode(list.name)}: [');
    var count = 0;
    // Below every number SQLite gives.
    var after = -1 << 63;
    while (true) {
      final rows = await reader.sql(
        'SELECT t.rowid AS _row, t.*${list.more} FROM ${list.table} t '
        'WHERE t.rowid > ? AND ${inBin ? '' : 'NOT '}${list.hidden ?? '0'} '
        'AND NOT ${list.leftOut} '
        'ORDER BY t.rowid LIMIT $_rowsAtOnce',
        [after],
      );
      if (rows.isEmpty) break;
      after = rows.last.columns['_row']! as int;
      final text = StringBuffer();
      for (final Row(:columns) in rows) {
        final fields = exportFields(columns, withBin: inBin);
        if (list.table == 'exercise') {
          fields['name'] =
              columns['own_name'] ??
              exercises.byKey[columns['id']]?.nameIn(language);
        }
        text.write(
          '${count++ == 0 ? '' : ','}\n$indent  ${jsonEncode(fields)}',
        );
      }
      await write('$text');
      if (rows.length < _rowsAtOnce) break;
    }
    await write('${count == 0 ? '' : '\n$indent'}]${last ? '' : ','}\n');
    return count;
  }
}
