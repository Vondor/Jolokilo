// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
// The calls to the phone can only be seen there, `BEGIN` and `COMMIT` too.
// ignore: implementation_imports
import 'package:sqflite_common_ffi/src/database_factory_ffi_io.dart';
// ignore: implementation_imports
import 'package:sqflite_common_ffi/src/sqflite_import.dart';

/// How sqflite's part for Android runs statements on a slow phone:
///
/// - all connections share one thread, one call after the other;
/// - every transaction locks all other connections out, readers too;
/// - a query that finds the database locked asks 50 times more, and waits for
///   `busy_timeout` each time (`nativeExecuteForCursorWindow`). Meanwhile the
///   thread does nothing else, not even the `COMMIT` it waits for.
final class OneThread {
  /// Set it once everything is prepared.
  Duration perCall = Duration.zero;

  /// Queries that found the database locked.
  final locked = <String>[];

  /// How long the thread did nothing but wait for a lock.
  Duration blocked = Duration.zero;

  /// By connection.
  final _patience = <Object?, int>{};
  Future<void> _last = Future.value();

  late final DatabaseFactory factory = buildDatabaseFactory(
    tag: 'one thread',
    invokeMethod: (method, [arguments]) {
      final before = _last;
      final mine = Completer<void>();
      _last = mine.future;
      return () async {
        await before;
        try {
          return await _call(method, arguments);
        } finally {
          mine.complete();
        }
      }();
    },
  );

  Future<Object?> _call(String method, Object? arguments) async {
    final of = arguments is Map ? arguments : const <Object?, Object?>{};
    var sql = '${of['sql'] ?? ''}';
    if (method == 'execute' && sql.startsWith('BEGIN')) {
      sql = 'BEGIN EXCLUSIVE';
      arguments = {...of, 'sql': sql};
    }
    if (RegExp(r'busy_timeout = (\d+)').firstMatch(sql) case final its?) {
      _patience[of['id']] = int.parse(its[1]!);
      // SQLite itself must not wait here, that would stop the whole test.
      arguments = {...of, 'sql': 'PRAGMA busy_timeout = 0'};
    }
    if (perCall > Duration.zero) await Future<void>.delayed(perCall);
    try {
      return await ffiMethodCallHandleNoIsolate(
        FfiMethodCall(method, arguments),
      );
    } on DatabaseException catch (error) {
      if (method != 'query' || !'$error'.contains('locked')) rethrow;
      locked.add(sql);
      final wait = Duration(
        // Android's own patience, if nobody said anything else.
        milliseconds: 51 * ((_patience[of['id']] ?? 2500) + 1),
      );
      blocked += wait;
      await Future<void>.delayed(wait);
      rethrow;
    }
  }
}

/// Runs [action] with files that take [pause] for each part that is read or
/// written.
R withSlowFiles<R>(R Function() action, {required Duration pause}) {
  final zone = Zone.current;
  return IOOverrides.runZoned(
    action,
    createFile: (path) => _SlowFile(zone.run(() => File(path)), pause),
  );
}

final class _SlowFile implements File {
  _SlowFile(this._file, this._pause);
  final File _file;
  final Duration _pause;

  @override
  String get path => _file.path;
  @override
  Uri get uri => _file.uri;
  @override
  Directory get parent => _file.parent;
  @override
  bool existsSync() => _file.existsSync();
  @override
  Future<bool> exists() => _file.exists();
  @override
  int lengthSync() => _file.lengthSync();
  @override
  Future<int> length() => _file.length();
  @override
  Uint8List readAsBytesSync() => _file.readAsBytesSync();
  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();
  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) => _file.writeAsBytes(bytes, mode: mode, flush: flush);
  @override
  Future<File> rename(String newPath) => _file.rename(newPath);
  @override
  Future<FileSystemEntity> delete({bool recursive = false}) =>
      _file.delete(recursive: recursive);
  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async =>
      _SlowAccess(await _file.open(mode: mode), _pause);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _SlowAccess implements RandomAccessFile {
  _SlowAccess(this._access, this._pause);
  final RandomAccessFile _access;
  final Duration _pause;

  @override
  Future<Uint8List> read(int count) async {
    await Future<void>.delayed(_pause);
    return _access.read(count);
  }

  @override
  Future<RandomAccessFile> writeFrom(
    List<int> buffer, [
    int start = 0,
    int? end,
  ]) async {
    await Future<void>.delayed(_pause);
    return _access.writeFrom(buffer, start, end);
  }

  @override
  Future<RandomAccessFile> setPosition(int position) =>
      _access.setPosition(position);
  @override
  Future<RandomAccessFile> flush() => _access.flush();
  @override
  Future<void> close() => _access.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
