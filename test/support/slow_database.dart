// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Lets every step of the database take [pause], as on a slow phone. In the
/// other tests it answers at once, and then nobody can be faster than it.
final class SlowFactory implements DatabaseFactory {
  SlowFactory(this._factory);

  final DatabaseFactory _factory;

  /// Set it once everything is prepared.
  Duration pause = Duration.zero;

  Future<R> slowly<R>(Future<R> Function() step) async {
    if (pause > Duration.zero) await Future<void>.delayed(pause);
    return step();
  }

  @override
  Future<Database> openDatabase(
    String path, {
    OpenDatabaseOptions? options,
  }) async =>
      _SlowDatabase(await _factory.openDatabase(path, options: options), this);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

base class _Slow implements DatabaseExecutor {
  _Slow(this._executor, this._factory);

  final DatabaseExecutor _executor;
  final SlowFactory _factory;

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) =>
      _factory.slowly(() => _executor.execute(sql, arguments));

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) => _factory.slowly(() => _executor.rawQuery(sql, arguments));

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) => _factory.slowly(
    () => _executor.query(
      table,
      distinct: distinct,
      columns: columns,
      where: where,
      whereArgs: whereArgs,
      groupBy: groupBy,
      having: having,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    ),
  );

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _factory.slowly(
    () => _executor.insert(
      table,
      values,
      nullColumnHack: nullColumnHack,
      conflictAlgorithm: conflictAlgorithm,
    ),
  );

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _factory.slowly(
    () => _executor.update(
      table,
      values,
      where: where,
      whereArgs: whereArgs,
      conflictAlgorithm: conflictAlgorithm,
    ),
  );

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _factory.slowly(
        () => _executor.delete(table, where: where, whereArgs: whereArgs),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _SlowTransaction extends _Slow implements Transaction {
  _SlowTransaction(super.executor, super.factory);
}

final class _SlowDatabase extends _Slow implements Database {
  _SlowDatabase(Database super.executor, super.factory);

  Database get _database => _executor as Database;

  @override
  String get path => _database.path;

  @override
  Future<R> transaction<R>(
    Future<R> Function(Transaction transaction) action, {
    bool? exclusive,
  }) => _database.transaction(
    (it) => action(_SlowTransaction(it, _factory)),
    exclusive: exclusive,
  );

  @override
  Future<R> readTransaction<R>(
    Future<R> Function(Transaction transaction) action,
  ) =>
      _database.readTransaction((it) => action(_SlowTransaction(it, _factory)));

  @override
  Future<void> close() => _database.close();
}
