// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

/// A file at a [BackupPlace].
typedef PlacedFile = ({String name, int bytes});

/// Why a place did not do what was asked.
enum PlaceProblem {
  /// No room left at the place.
  full,

  /// The place is no longer there, or the app may no longer use it. The user
  /// has to choose it again.
  gone,

  /// The place can't be reached now, for example without a network. Nothing is
  /// wrong with it as far as anybody knows.
  offline,

  /// The file asked for is not there.
  noSuchFile,

  /// Anything else. Trying again later can help.
  failed,
}

final class PlaceException implements Exception {
  const PlaceException(this.problem, [this.detail]);

  final PlaceProblem problem;

  /// For the log, never for the screen.
  final String? detail;

  @override
  String toString() => 'PlaceException: ${problem.name} ${detail ?? ''}';
}

/// Where backups are kept: a folder on the phone, later also other places. It
/// knows nothing about what is in the files.
///
/// Every method throws a [PlaceException] and nothing else if it fails.
abstract interface class BackupPlace {
  /// The files directly at the place, in no particular order, also those that
  /// are not from this app.
  Future<List<PlacedFile>> list();

  /// Puts a copy of [from] there as [name]. It returns only when the whole file
  /// is there. A file that already has the name is never touched: that fails.
  /// After a failure no file with [name] is left behind, as far as the place
  /// allows it.
  Future<void> write(String name, File from);

  /// Copies the file [name] to [to] on the phone.
  Future<void> read(String name, File to);

  Future<void> delete(String name);
}
