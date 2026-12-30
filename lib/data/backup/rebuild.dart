// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:sqflite/sqlite_api.dart';

import '../columns.dart';
import '../database.dart';
import '../database_opener.dart';
import '../database_problem.dart';
import '../layout.dart';
import '../patience.dart';
import '../tables.dart';

/// The file is not what a backup of this app holds.
final class NotOurDatabase implements Exception {
  const NotOurDatabase(this.what);
  final String what;
  @override
  String toString() => 'NotOurDatabase: $what';
}

/// Makes a database of this app's own layout in the empty [folder] and fills
/// it with the rows of [received], a file from outside.
///
/// The file itself never becomes the app's database. Whatever it brings beside
/// rows (rules, views, triggers, looser tables) stays behind, and each row has
/// to pass the checks of our own tables. After that the normal migrations run,
/// and every record is read once, as the app will.
///
/// Throws a [NotOurDatabase] or whatever SQLite and the records say; a
/// [DatabaseProblem] if the layout is newer.
Future<JolokiloDatabase> rebuildFrom(
  File received, {
  required Directory folder,
  required DatabaseFactory factory,
  required Layout layout,
}) async {
  // Never opened directly: Android would replace a damaged file by an empty
  // one without saying so. A file attached to a database in memory only gives
  // an error.
  final memory = await patiently(
    () => factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    ),
  );
  try {
    await memory.execute('ATTACH DATABASE ? AS received', [received.path]);
    final version = await _number(memory, 'received.user_version');
    if (version > layout.version) {
      throw const DatabaseProblem(DatabaseProblemKind.newer);
    }
    if (version < 1 ||
        await _number(memory, 'received.application_id') !=
            jolokiloApplicationId) {
      throw const NotOurDatabase('not marked as ours');
    }

    // Created the normal way, with the layout the rows were stored in.
    final empty = DatabaseOpener(
      factory,
      folder.path,
      layout: Layout([...layout.migrations.take(version)]),
    );
    await (await empty.open()).close();
    await memory.execute('ATTACH DATABASE ? AS fresh', [
      empty.files.database.path,
    ]);
    await memory.rawQuery('PRAGMA fresh.synchronous = FULL');

    final tables = await _tables(memory, 'fresh');
    await _onlyTables(memory, tables);
    // Checks its pages, but does not run the rules it brings along.
    await memory.rawQuery('PRAGMA ignore_check_constraints = ON');
    final pages = await memory.rawQuery('PRAGMA received.quick_check(1)');
    if (pages.firstOrNull?.values.firstOrNull != 'ok') {
      throw const NotOurDatabase('damaged');
    }
    await memory.rawQuery('PRAGMA ignore_check_constraints = OFF');

    await memory.transaction((transaction) async {
      for (final table in tables) {
        final columns = await _columns(transaction, 'fresh', table);
        final theirs = await _columns(transaction, 'received', table);
        if (theirs.length != columns.length ||
            !theirs.toSet().containsAll(columns)) {
          throw NotOurDatabase('columns of $table');
        }
        // With the rowid: it is the order in which things were stored.
        final names = ['rowid', for (final it in columns) '"$it"'].join(', ');
        await transaction.execute('DELETE FROM fresh."$table"');
        await transaction.execute(
          'INSERT INTO fresh."$table" ($names) '
          'SELECT $names FROM received."$table" NOT INDEXED',
        );
        final counts = await transaction.rawQuery(
          'SELECT (SELECT count(*) FROM fresh."$table") AS here, '
          '(SELECT count(*) FROM received."$table" NOT INDEXED) AS there',
        );
        if (counts.single['here'] != counts.single['there']) {
          throw NotOurDatabase('rows of $table');
        }
      }
    });
    final broken = await memory.rawQuery('PRAGMA fresh.foreign_key_check');
    if (broken.isNotEmpty) throw const NotOurDatabase('broken links');
  } finally {
    await memory.close();
  }

  final database = await DatabaseOpener(
    factory,
    folder.path,
    layout: layout,
  ).open();
  try {
    await _readAll(database);
    return database;
  } catch (_) {
    await database.close();
    rethrow;
  }
}

/// SQLite's and Android's own ones aside.
const _foreignTables =
    "name NOT LIKE 'sqlite^_%' ESCAPE '^' "
    "AND name <> 'android_metadata'";

Future<Set<String>> _tables(DatabaseExecutor database, String schema) async => {
  for (final row in await database.rawQuery(
    "SELECT name FROM $schema.sqlite_master WHERE type = 'table' "
    'AND $_foreignTables',
  ))
    row['name']! as String,
};

/// Refuses everything that could do more than hold rows.
Future<void> _onlyTables(Database database, Set<String> expected) async {
  final strange = await database.rawQuery(
    'SELECT count(*) AS n FROM received.sqlite_master '
    "WHERE type NOT IN ('table', 'index') "
    "OR (type = 'table' AND coalesce(sql, '') NOT LIKE 'CREATE TABLE%')",
  );
  if (strange.single['n'] != 0) throw const NotOurDatabase('not only tables');
  final found = await _tables(database, 'received');
  if (found.length != expected.length || !found.containsAll(expected)) {
    throw const NotOurDatabase('other tables');
  }
}

Future<List<String>> _columns(
  DatabaseExecutor database,
  String schema,
  String table,
) async => [
  for (final row in await database.rawQuery(
    'PRAGMA $schema.table_info("$table")',
  ))
    row['name']! as String,
];

Future<int> _number(DatabaseExecutor database, String pragma) async =>
    (await database.rawQuery('PRAGMA $pragma')).single.values.single! as int;

/// Whatever the app can't read would stop it later, at a moment when nobody
/// thinks of the backup any more. A few rows at a time, to keep memory small.
Future<void> _readAll(JolokiloDatabase database) async {
  const atOnce = 500;
  Future<void> each(String table, void Function(Row row) read) async {
    int? last;
    while (true) {
      final rows = await database.read.sql(
        'SELECT rowid AS _row, * FROM $table '
        '${last == null ? '' : 'WHERE rowid > ? '}'
        'ORDER BY rowid LIMIT $atOnce',
        [?last],
      );
      rows.forEach(read);
      if (rows.length < atOnce) return;
      last = rows.last.columns['_row']! as int;
    }
  }

  for (final table in recordTables) {
    await each(table.name, table.recordOf);
  }
  await each(
    'setting',
    (row) => jsonDecode(row.columns['value_json']! as String),
  );
}
