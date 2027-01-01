// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

/// The names that this app gives its backups, such as
/// `jolokilo-2026-12-29-18.05-1a2b3c4d-12.jolokilo`: when, the beginning of the
/// series, and the number. A name proves nothing about what is in the file.
final backupName = RegExp(
  r'^jolokilo-\d{4}-\d\d-\d\d-\d\d\.\d\d-([0-9a-f]{8})-([1-9]\d{0,8})'
  r'\.jolokilo$',
);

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

  /// The place does not let the app at its files, though it knows it. Trying
  /// again does not help, and neither does choosing it again: the user has to
  /// allow it there.
  refused,

  /// The place works, but the folder in it that held the backups is gone:
  /// deleted, renamed or moved. A new one is made only if the user says so.
  missing,

  /// There can't be a folder where it was asked for: a file has its name, or
  /// the place does not take such a name.
  noFolder,

  /// The app may look into the folder, but not change what is in it.
  readOnly,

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

/// A place on the other side of a network. It can be away at any time, every
/// byte costs, and it gives up by itself on what takes too long.
abstract interface class DistantPlace implements BackupPlace {
  /// More than any step with a file of so many [bytes] can take until the place
  /// itself has given up. Whoever waits longer than that waits for nothing.
  Duration longest(int bytes);

  /// Another one for each server, user, folder and sign-in. What was found in a file at
  /// one place says nothing about a file with the same name at another. It names
  /// nobody, so it may be stored anywhere. Empty: nothing may be remembered.
  String get mark;
}
