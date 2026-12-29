// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:sqflite/sqlite_api.dart';

/// Runs [action] again for up to [atMost] as long as another connection keeps
/// the database busy.
///
/// SQLite can wait by itself, but sqflite runs all connections of the app on
/// one thread: while one connection waits there, the other one can't finish
/// what it is waiting for. So every connection waits only [waitInSqlite], and
/// the longer wait happens here, where it blocks nobody.
Future<R> patiently<R>(
  Future<R> Function() action, {
  Duration atMost = const Duration(seconds: 10),
}) async {
  final waiting = Stopwatch()..start();
  while (true) {
    try {
      return await action();
    } on DatabaseException catch (error) {
      if (!isBusy(error) || waiting.elapsed > atMost) rethrow;
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

const waitInSqlite = Duration(milliseconds: 50);

/// SQLITE_BUSY, in any of its forms.
bool isBusy(DatabaseException error) =>
    (error.getResultCode() ?? 0) & 0xFF == 5 ||
    '$error'.contains('database is locked');
