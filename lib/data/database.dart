// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:sqflite/sqlite_api.dart';

import 'columns.dart';
import 'patience.dart';
import 'tables.dart';

/// The open database. Get it from `DatabaseOpener`.
///
/// Reading: `database.read.all(Plans.table, ...)`. Writing happens only inside
/// [write], and everything written in one call is stored completely or not at
/// all, also when the phone goes off in the middle:
///
/// ```dart
/// await database.write((writer) async {
///   await writer.change(Folders.table, old.id, [Folders.isCurrent(false)]);
///   await writer.change(Folders.table, next.id, [Folders.isCurrent(true)]);
/// });
/// ```
///
/// Queries for one part of the app go into a file of that part under
/// `lib/data/`, rules into `lib/domain/`, never into a screen.
final class JolokiloDatabase {
  /// The second argument opens another connection to the same file, one that
  /// can't write.
  JolokiloDatabase(this._database, {required this._openToRead})
    : read = Reader._patient(_database, null);

  final Database _database;
  final Future<Database> Function() _openToRead;

  /// Single questions to the database.
  final Reader read;

  final _changes = StreamController<void>.broadcast();
  int? _outsideVersion;

  /// How many transactions of this object run or wait for their turn, and what
  /// ends with the last one.
  var _transactions = 0;
  Completer<void>? _quiet;

  /// Ends with [readTogetherBeside], if one is under way.
  Future<void>? _reading;

  /// Sends an event after every write that was stored through this object.
  /// Screens read again then. For writes by another part of the app see
  /// [noticeOutsideChanges].
  Stream<void> get changes => _changes.stream;

  /// Several questions that must fit together: nothing is written in between.
  /// The same rules as for [write] apply to [action].
  Future<R> readTogether<R>(Future<R> Function(Reader reader) action) =>
      _transaction(
        () => _database.readTransaction(
          (transaction) => action(Reader._(transaction)),
        ),
      );

  // On Android a statement that meets a damaged page deletes the whole
  // database, on every connection that can write (sqflite opens those with
  // Android's DefaultDatabaseErrorHandler, only read-only ones with a handler
  // that does nothing). So what reads everything, and by that finds every
  // damage there is, does it on a connection of its own that can't write.

  /// For reading much: a damaged database gives an error and stays as it is.
  /// Each question stands for itself, and others can write in between.
  Future<R> readBeside<R>(Future<R> Function(Reader reader) look) async {
    final database = await patiently(() => between(_openToRead));
    try {
      final reader = Reader._patient(database, this);
      await reader.sql(_noWaiting);
      return await look(reader);
    } finally {
      await database.close();
    }
  }

  /// As [readBeside], but everything [look] reads is from one moment. Until it
  /// is done, whoever writes waits. [look] can run more than once, each time
  /// from the start, and asks nothing but its reader.
  Future<R> readTogetherBeside<R>(Future<R> Function(Reader reader) look) =>
      _alone(
        () => patiently(() async {
          final database = await _openToRead();
          try {
            await database.rawQuery(_noWaiting);
            // sqflite begins no transaction on a read-only connection, not in
            // `readTransaction` either: each question would see another moment.
            // And Android makes `BEGIN EXCLUSIVE` out of a `BEGIN`, which an
            // older SQLite may refuse there. Closing ends this one.
            await database.execute('SAVEPOINT one_moment');
            return await look(Reader._(database));
          } finally {
            await database.close();
          }
        }),
      );

  static final _noWaiting =
      'PRAGMA busy_timeout = ${waitInSqlite.inMilliseconds}';

  /// Runs [action] when no transaction of this object is under way, and lets
  /// none begin before it is done. They would only fail at the lock, again and
  /// again, and give up if it takes long.
  Future<R> _alone<R>(Future<R> Function() action) async {
    while (_reading != null || _transactions > 0) {
      await (_reading ?? (_quiet ??= Completer()).future);
    }
    final done = Completer<void>();
    _reading = done.future;
    try {
      return await action();
    } finally {
      _reading = null;
      done.complete();
    }
  }

  Future<R> _transaction<R>(Future<R> Function() action) async {
    while (_reading != null) {
      await _reading;
    }
    _transactions++;
    try {
      return await patiently(action);
    } finally {
      if (--_transactions == 0) {
        _quiet?.complete();
        _quiet = null;
      }
    }
  }

  /// Runs one [question] of another connection to the same file when no
  /// transaction of this one is under way. Never call it inside one.
  ///
  /// On Android a transaction locks all other connections out, and a query that
  /// finds the database locked holds up the only thread there is, so also the
  /// end of that transaction. Nobody waits for the [question]: only its own
  /// time on that thread counts, so it is a short one.
  Future<R> between<R>(Future<R> Function() question) async {
    while (_transactions > 0) {
      await (_quiet ??= Completer()).future;
    }
    return question();
  }

  /// Stores all that [action] writes, or nothing if it throws. Another part of
  /// the app that writes at the same moment has its turn before or after.
  ///
  /// Inside, use only the writer, not this object, and wait for nothing but
  /// the database. [action] can run more than once, each time from the start,
  /// so it changes nothing but the database.
  Future<R> write<R>(Future<R> Function(Writer writer) action) async {
    final result = await _transaction(
      () =>
          _database.transaction((transaction) => action(Writer._(transaction))),
    );
    _sayChanged();
    return result;
  }

  /// Sends an event on [changes] if another connection, for example the
  /// buttons of a notification, stored something since the last call. Call it
  /// when the app comes back to the front.
  Future<void> noticeOutsideChanges() async {
    final rows = await patiently(
      () => _database.rawQuery('PRAGMA data_version'),
    );
    final version = rows.single.values.single! as int;
    final isNew = _outsideVersion != null && _outsideVersion != version;
    _outsideVersion = version;
    if (isNew) _sayChanged();
  }

  Future<void> close() async {
    await _database.close();
    await _changes.close();
  }

  void _sayChanged() {
    if (!_changes.isClosed) _changes.add(null);
  }
}

/// Which rows of a table with a bin are read.
enum Bin { without, only, included }

/// Reads records, by default without those in the bin.
base class Reader {
  /// Inside a transaction, which is repeated as a whole if need be.
  Reader._(this._executor) : _isPatient = false, _beside = null;

  /// Outside of one, each question by itself.
  Reader._patient(this._executor, this._beside) : _isPatient = true;

  final DatabaseExecutor _executor;
  final bool _isPatient;
  final JolokiloDatabase? _beside;

  Future<List<Columns>> _ask(Future<List<Columns>> Function() question) =>
      switch (_beside) {
        final other? => patiently(() => other.between(question)),
        null => _isPatient ? patiently(question) : question(),
      };

  /// The record with this key, or null. One in the bin is found too, since
  /// whoever knows the key means exactly that one.
  Future<T?> one<T>(RecordTable<T> table, String key) async => (await all(
    table,
    where: [
      {table.key: key},
    ],
    bin: Bin.included,
  )).firstOrNull;

  /// All records whose fields have the values in [where], for example
  /// `where: [Plans.folderId(folder.id)]`. [orderBy] is SQL, such as
  /// `position` or `started_utc_ms DESC`.
  Future<List<T>> all<T>(
    RecordTable<T> table, {
    List<Columns> where = const [],
    String? orderBy,
    int? limit,
    Bin bin = Bin.without,
  }) async {
    final wanted = mergeColumns(where);
    final conditions = [
      for (final MapEntry(:key, :value) in wanted.entries)
        value == null ? '$key IS NULL' : '$key = ?',
      if (table.hasBin && bin == Bin.without) 'deleted_utc_ms IS NULL',
      if (table.hasBin && bin == Bin.only) 'deleted_utc_ms IS NOT NULL',
    ];
    final rows = await _ask(
      () => _executor.query(
        table.name,
        where: conditions.isEmpty ? null : conditions.join(' AND '),
        whereArgs: [...wanted.values.nonNulls],
        orderBy: orderBy,
        limit: limit,
      ),
    );
    return [for (final row in rows) table.recordOf(Row(row))];
  }

  /// For questions over several tables. Tables with a bin need
  /// `deleted_utc_ms IS NULL` in the SQL. Only for code in `lib/data/`.
  Future<List<Row>> sql(String sql, [List<Object?> values = const []]) async =>
      [
        for (final row in await _ask(() => _executor.rawQuery(sql, values)))
          Row(row),
      ];

  /// A setting as it was stored, or null if it never was.
  Future<Object?> setting(String key) async {
    final rows = await _ask(
      () => _executor.query('setting', where: 'key = ?', whereArgs: [key]),
    );
    return rows.isEmpty
        ? null
        : jsonDecode(rows.single['value_json']! as String);
  }
}

/// Reads and writes inside one transaction.
final class Writer extends Reader {
  Writer._(super.executor) : super._();

  Future<void> add<T>(RecordTable<T> table, T record) async {
    await _executor.insert(table.name, table.columnsOf(record));
  }

  /// The same as [add] for each of [records], but in one statement: for many
  /// small ones that belong together. Each statement is a trip to Android.
  Future<void> addAll<T>(RecordTable<T> table, Iterable<T> records) async {
    final rows = [for (final it in records) table.columnsOf(it)];
    if (rows.isEmpty) return;
    final names = [...rows.first.keys];
    // Older versions of SQLite take 999 values.
    final most = 999 ~/ names.length;
    final places = '(${List.filled(names.length, '?').join(', ')})';
    for (var from = 0; from < rows.length; from += most) {
      final some = rows.skip(from).take(most);
      await _executor.rawInsert(
        'INSERT INTO ${table.name} (${names.join(', ')}) '
        'VALUES ${List.filled(some.length, places).join(', ')}',
        [
          for (final row in some)
            for (final name in names) row[name],
        ],
      );
    }
  }

  /// Changes only the fields named in [changes], so that two parts of the app
  /// that change different fields don't undo each other's work.
  Future<void> change<T>(
    RecordTable<T> table,
    String key,
    List<Columns> changes,
  ) async {
    final count = await _executor.update(
      table.name,
      mergeColumns(changes),
      where: '${table.key} = ?',
      whereArgs: [key],
    );
    if (count == 0) throw StateError('There is no ${table.name} "$key"');
  }

  /// Erases for good, together with what belongs to it. For the bin, change
  /// `deletion` instead.
  Future<void> erase<T>(RecordTable<T> table, String key) async {
    await _executor.delete(
      table.name,
      where: '${table.key} = ?',
      whereArgs: [key],
    );
  }

  /// Stores a setting: a text, a number, yes or no, or a list or map of them.
  /// Never a password or a token. Null goes back to "never stored".
  Future<void> setSetting(String key, Object? value) async {
    await _executor.delete('setting', where: 'key = ?', whereArgs: [key]);
    if (value != null) {
      await _executor.insert('setting', {
        'key': key,
        'value_json': jsonEncode(value),
      });
    }
  }

  /// For changes [change] can't do. Only for code in `lib/data/`.
  Future<void> run(String sql, [List<Object?> values = const []]) =>
      _executor.execute(sql, values);
}
