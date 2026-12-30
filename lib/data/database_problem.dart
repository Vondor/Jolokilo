// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:sqflite/sqlite_api.dart';

/// Why the database could not be opened. In every case the user's data is as
/// it was before.
enum DatabaseProblemKind {
  /// Written by a newer version of the app. Not touched.
  newer,

  /// No room on the phone for the copy before an update, or for the update.
  phoneFull,

  /// The copy before an update failed for another reason. No update ran.
  copyFailed,

  /// The update failed and the old file is back in its place.
  updateFailed,

  /// The file can't be read. Not touched.
  damaged,

  /// The file is gone or empty, although copies from before an update show
  /// that there was one. Nothing new was made in its place.
  missing,

  /// Another part of the app kept the database busy for too long.
  busy,

  /// Only for a part beside the app, such as a notification: the app itself
  /// has to be opened first.
  openAppFirst,
}

final class DatabaseProblem implements Exception {
  const DatabaseProblem(this.kind, [this.cause, this.copyMade]);

  const DatabaseProblem.missing(DateTime this.copyMade)
    : kind = DatabaseProblemKind.missing,
      cause = null;

  final DatabaseProblemKind kind;

  /// The time of the newest copy that can take its place: always for
  /// [DatabaseProblemKind.missing], and for [DatabaseProblemKind.damaged] if
  /// there is one.
  final DateTime? copyMade;

  /// Neither shown nor logged, it can hold what the user stored.
  final Object? cause;

  @override
  // Without the cause: it can hold what the user stored.
  String toString() => 'Database problem: ${kind.name}';
}

/// Whether [error], from writing a file or the database, means that the phone
/// has no room left.
bool isPhoneFull(Object? error) => switch (error) {
  FileSystemException(:final osError) =>
    osError?.errorCode == 28 || osError?.errorCode == 122, // ENOSPC, EDQUOT
  // SQLITE_FULL
  DatabaseException() =>
    error.getResultCode() == 13 ||
        '$error'.contains('database or disk is full'),
  _ => false,
};
