// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The app ends at a step that can be chosen: from then on nothing it does
/// reaches the disk any more, no tidying up either. As if it was killed there,
/// but at every step, one after the other.
final class Dying {
  Dying(this.atStep);

  final int atStep;
  int steps = 0;
  bool get isDead => steps >= atStep;
  String? lastStep;
  final _open = <Database>[];

  /// Before everything that changes the disk. True for the last step.
  bool step(String what) {
    if (isDead) throw const Dead();
    steps++;
    if (isDead) lastStep = what;
    return isDead;
  }

  void change(String what) {
    if (step(what)) throw const Dead();
  }

  void look() {
    if (isDead) throw const Dead();
  }

  Future<R> run<R>(Future<R> Function() body) =>
      IOOverrides.runWithIOOverrides(body, _Overrides(this));

  late final DatabaseFactory factory = _Factory(this);

  /// The system closes what a killed app had open.
  Future<void> closeAll() async {
    for (final it in _open) {
      await it.close();
    }
  }
}

final class Dead implements Exception {
  const Dead();
}

final class _Overrides extends IOOverrides {
  _Overrides(this.app);
  final Dying app;

  @override
  File createFile(String path) => _File(app, super.createFile(path));
  @override
  Directory createDirectory(String path) =>
      _Directory(app, super.createDirectory(path));
}

final class _File implements File {
  _File(this.app, this.file);
  final Dying app;
  final File file;

  @override
  String get path => file.path;
  @override
  Uri get uri => file.uri;
  @override
  bool existsSync() {
    app.look();
    return file.existsSync();
  }

  @override
  int lengthSync() {
    app.look();
    return file.lengthSync();
  }

  @override
  Future<int> length() {
    app.look();
    return file.length();
  }

  @override
  DateTime lastModifiedSync() => file.lastModifiedSync();

  @override
  Future<File> rename(String newPath) async {
    app.change('rename $path');
    return _File(app, await file.rename(newPath));
  }

  @override
  Future<File> copy(String newPath) async {
    app.change('copy $path');
    return _File(app, await file.copy(newPath));
  }

  @override
  Future<File> delete({bool recursive = false}) async {
    app.change('delete $path');
    await file.delete();
    return this;
  }

  @override
  Future<Uint8List> readAsBytes() {
    app.look();
    return file.readAsBytes();
  }

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) async {
    if (app.step('write $path')) {
      await file.writeAsBytes(bytes.sublist(0, bytes.length ~/ 2));
      throw const Dead();
    }
    await file.writeAsBytes(bytes);
    return this;
  }

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async {
    app.look();
    if (mode != FileMode.read) app.change('open $path');
    return _Access(app, await file.open(mode: mode));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Access implements RandomAccessFile {
  _Access(this.app, this.file);
  final Dying app;
  final RandomAccessFile file;

  @override
  Future<Uint8List> read(int count) {
    app.look();
    return file.read(count);
  }

  @override
  Future<RandomAccessFile> writeFrom(
    List<int> buffer, [
    int start = 0,
    int? end,
  ]) async {
    if (app.step('write to ${file.path}')) {
      await file.writeFrom(buffer, 0, buffer.length ~/ 2);
      throw const Dead();
    }
    await file.writeFrom(buffer);
    return this;
  }

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    await file.setPosition(position);
    return this;
  }

  @override
  Future<RandomAccessFile> flush() async {
    app.look();
    await file.flush();
    return this;
  }

  @override
  Future<void> close() => file.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Directory implements Directory {
  _Directory(this.app, this.directory);
  final Dying app;
  final Directory directory;

  @override
  String get path => directory.path;
  @override
  bool existsSync() {
    app.look();
    return directory.existsSync();
  }

  @override
  List<FileSystemEntity> listSync({
    bool recursive = false,
    bool followLinks = true,
  }) {
    app.look();
    return [
      for (final it in directory.listSync())
        it is File ? _File(app, it) : _Directory(app, it as Directory),
    ];
  }

  @override
  Future<Directory> create({bool recursive = false}) async {
    app.change('create $path');
    await directory.create(recursive: recursive);
    return this;
  }

  @override
  Future<Directory> delete({bool recursive = false}) async {
    app.change('delete $path');
    await directory.delete(recursive: recursive);
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Factory implements DatabaseFactory {
  _Factory(this.app);
  final Dying app;

  @override
  Future<Database> openDatabase(
    String path, {
    OpenDatabaseOptions? options,
  }) async {
    app.look();
    final database = await databaseFactoryFfi.openDatabase(
      path,
      options: options,
    );
    app._open.add(database);
    return _Database(app, database);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

base class _Executor implements DatabaseExecutor {
  _Executor(this.app, this.executor);
  final Dying app;
  final DatabaseExecutor executor;

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {
    app.change(sql);
    await executor.execute(sql, arguments);
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    app.look();
    return executor.rawQuery(sql, arguments);
  }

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
  }) async {
    app.look();
    return executor.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
    );
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    app.change('insert into $table');
    return executor.insert(table, values);
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    app.change('update $table');
    return executor.update(table, values, where: where, whereArgs: whereArgs);
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    app.change('delete from $table');
    return executor.delete(table, where: where, whereArgs: whereArgs);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Transaction extends _Executor implements Transaction {
  _Transaction(super.app, super.executor);
}

final class _Database extends _Executor implements Database {
  _Database(super.app, Database super.executor);

  Database get _database => executor as Database;

  @override
  Future<R> transaction<R>(
    Future<R> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    app.look();
    return _database.transaction((it) async {
      final result = await action(_Transaction(app, it));
      app.look();
      return result;
    }, exclusive: exclusive);
  }

  @override
  Future<R> readTransaction<R>(
    Future<R> Function(Transaction transaction) action,
  ) async {
    app.look();
    return _database.readTransaction((it) => action(_Transaction(app, it)));
  }

  @override
  Future<void> close() => _database.close();
}
