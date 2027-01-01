// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';

/// Why what somebody typed can't be a folder in a Nextcloud.
enum PathProblem {
  /// It has signs that no Nextcloud takes in a name, or it leads upwards.
  signs,
  tooLong,

  /// The address of a page, perhaps of the folder in the browser.
  address,

  /// Nextcloud needs a name like this for itself.
  reserved,
}

final class PathException implements Exception {
  const PathException(this.problem);

  final PathProblem problem;

  /// Without the path: it is somebody's own.
  @override
  String toString() => 'PathException: ${problem.name}';
}

/// The folder of this app, if nobody says anything else: at the top of
/// somebody's files.
const nextcloudFolderName = 'Jolokilo';

/// How deep it may lie, and how long a name may be in UTF-8. The second is
/// Nextcloud's own limit.
const mostFolders = 10;
const _longestName = 250;
const _longestPath = 1000;

/// They come with text that was copied, and nobody sees them. Not those that
/// hold an emoji together.
final _unseen = RegExp(
  '[\u200b\u200e\u200f\u202a-\u202e\u2060-\u2064\u2066-\u2069\ufeff]',
);
final _address = RegExp(r'^\s*https?:|://', caseSensitive: false);
final _signs = RegExp(r'[\\\x00-\x1f\x7f-\x9f]');
final _reserved = RegExp(
  r'^\.ht(?:access|passwd)$|\.(?:file)?part$',
  caseSensitive: false,
);

/// The folder of this app inside the one that somebody [typed], such as
/// `Backups/Jolokilo` for `Backups`, without a slash at either end. Nothing
/// typed is `Jolokilo`, and so is that itself. Throws a [PathException].
///
/// With the [server] that somebody typed or that is in use, such as
/// `cloud.example.org/nextcloud`, an address there is none either if it has no
/// `https://`.
String nextcloudPath(String typed, {String? server}) {
  if (_address.hasMatch(typed)) throw const PathException(PathProblem.address);
  final parts = [
    for (final part in typed.replaceAll(_unseen, '').split('/'))
      if (part.trim() case final name when name.isNotEmpty && name != '.') name,
  ];
  final host = _hostOf(server ?? '');
  if (host.contains('.') && parts.isNotEmpty && _hostOf(parts.first) == host) {
    throw const PathException(PathProblem.address);
  }
  if (parts.lastOrNull?.toLowerCase() == nextcloudFolderName.toLowerCase()) {
    parts.removeLast();
  }
  parts.add(nextcloudFolderName);
  for (final part in parts) {
    if (part == '..' || _signs.hasMatch(part) || _isBroken(part)) {
      throw const PathException(PathProblem.signs);
    }
    if (_reserved.hasMatch(part)) {
      throw const PathException(PathProblem.reserved);
    }
  }
  final path = parts.join('/');
  if (parts.length > mostFolders ||
      utf8.encode(path).length > _longestPath ||
      parts.any((it) => utf8.encode(it).length > _longestName)) {
    throw const PathException(PathProblem.tooLong);
  }
  return path;
}

String _hostOf(String address) => address
    .trim()
    .toLowerCase()
    .replaceFirst(RegExp('^https?://'), '')
    .split(RegExp('[/:?#]'))
    .first;

/// The folder for the backups of the app, if somebody's backups were found in
/// [path]: that one if it is called `Jolokilo`, otherwise that in it. The app
/// deletes old backups where it makes new ones, and in any other folder they
/// can be a collection of the user's.
String ownFolderIn(String path) {
  if (path.split('/').last == nextcloudFolderName) return path;
  final own = '$path/$nextcloudFolderName';
  return isNextcloudPath(own) ? own : nextcloudFolderName;
}

/// What to type to get [path], as short as it can be. Nothing for the usual
/// one.
String typedFor(String path) {
  if (path == nextcloudFolderName) return '';
  if (!path.endsWith('/$nextcloudFolderName')) return path;
  final around = path.substring(
    0,
    path.length - nextcloudFolderName.length - 1,
  );
  // Without the end, one in a folder of the same name would be that folder.
  return around.split('/').last.toLowerCase() ==
          nextcloudFolderName.toLowerCase()
      ? path
      : around;
}

/// Whether [path] is one folder below somebody's files and nothing else. For
/// what comes from a server or out of a storage: it need not be one that
/// [nextcloudPath] makes, a folder can have any name.
bool isNextcloudPath(String path) =>
    path.length <= 4000 &&
    path
        .split('/')
        .every(
          (it) =>
              it.isNotEmpty &&
              it != '.' &&
              it != '..' &&
              !it.contains(RegExp(r'[\\\x00-\x1f]')) &&
              !_isBroken(it),
        );

/// Half a sign, which has no form in an address.
bool _isBroken(String text) =>
    text.runes.any((it) => it >= 0xd800 && it < 0xe000);
