// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'backup_place.dart';
import 'nextcloud_address.dart';
import 'nextcloud_connection.dart';
import 'nextcloud_folder.dart';
import 'nextcloud_path.dart';
import 'nextcloud_sign_in.dart';
import 'nextcloud_xml.dart';

/// A folder in somebody's Nextcloud with files that are called like backups of
/// this app. [names] are those files.
typedef FoundFolder = ({String path, List<String> names, DateTime? changed});

/// More than anybody has: ten for each phone and plan to start anew.
const _mostFiles = 500;

/// Where in somebody's Nextcloud backups of this app lie. On a new phone nobody
/// has to remember what they once typed.
///
/// It asks the server for files with names like those of our backups, in all
/// folders of this user and in those that others share with them. The server
/// compares the names, so nothing about any other file comes back, and of these
/// only names, sizes and times. What is in the trash is not among them.
///
/// Throws a [PlaceException]: [PlaceProblem.failed] also if the server can't
/// search.
Future<List<FoundFolder>> findNextcloudFolders(
  NextcloudAccount account, {
  HttpClient Function()? newClient,
  // Somebody waits, and without an answer there is another way.
  NetLimits limits = const NetLimits(answer: Duration(seconds: 30)),
}) => withNextcloud(
  () => NextcloudConnection(
    account.server,
    loginName: account.loginName,
    password: account.appPassword,
    newClient: newClient,
    limits: limits,
  ),
  (connection) async {
    final at = addressOf(account.server, ['remote.php', 'dav', '']);
    final answer = await connection.ask(
      'SEARCH',
      at,
      headers: const {
        HttpHeaders.contentTypeHeader: 'application/xml; charset=utf-8',
      },
      body: utf8.encode(_question(account.userId)),
      most: 4 * 1024 * 1024,
    );
    switch (answer.status) {
      case HttpStatus.multiStatus:
        break;
      case HttpStatus.unauthorized:
        throw const PlaceException(PlaceProblem.gone, 'SEARCH 401');
      case HttpStatus.forbidden:
        throw const PlaceException(PlaceProblem.refused, 'SEARCH 403');
      default:
        throw PlaceException(PlaceProblem.failed, 'SEARCH ${answer.status}');
    }
    final home = addressOf(account.server, [
      ...['remote.php', 'dav', 'files', account.userId],
    ]).pathSegments;
    final folders = <String, ({List<String> names, DateTime? changed})>{};
    for (final entry in readDavEntries(answer.body, at)) {
      final path = entry.path;
      // The server's comparison is not as exact as ours.
      if (path.isEmpty || !backupName.hasMatch(path.last)) continue;
      // A file at the top of their files lies in no folder that could be ours.
      if (entry.isFolder || path.length < home.length + 2) continue;
      if (!_beginsWith(path, home)) continue;
      // A name from a server could hold a slash as `%2F`.
      final parts = path.sublist(home.length, path.length - 1);
      final folder = parts.join('/');
      if (parts.any((it) => it.contains('/')) || !isNextcloudPath(folder)) {
        continue;
      }
      final before = folders[folder];
      final changed = entry.changed;
      folders[folder] = (
        names: [...?before?.names, path.last],
        changed:
            before?.changed == null ||
                changed != null && changed.isAfter(before!.changed!)
            ? changed ?? before?.changed
            : before!.changed,
      );
    }
    return [
      for (final MapEntry(key: path, value: (:names, :changed))
          in folders.entries)
        (path: path, names: names, changed: changed),
    ];
  },
);

bool _beginsWith(List<String> path, List<String> start) {
  for (var i = 0; i < start.length; i++) {
    if (path[i] != start[i]) return false;
  }
  return true;
}

/// What [backupName] takes, in the words of the server: `_` is any sign and `%`
/// any number of them, and small and capital letters are the same.
const _like = 'jolokilo-____-__-__-__.__-________-%.jolokilo';

/// As in Nextcloud's manual for developers. The newest first, so that a limit
/// leaves out only old ones.
String _question(String userId) =>
    '<?xml version="1.0" encoding="UTF-8"?>'
    '<d:searchrequest xmlns:d="DAV:"><d:basicsearch>'
    '<d:select><d:prop><d:resourcetype/><d:getcontentlength/>'
    '<d:getlastmodified/></d:prop></d:select>'
    // Encoded, nothing in it can be taken for a part of the question.
    '<d:from><d:scope><d:href>/files/${Uri.encodeComponent(userId)}</d:href>'
    '<d:depth>infinity</d:depth></d:scope></d:from>'
    '<d:where><d:like><d:prop><d:displayname/></d:prop>'
    '<d:literal>$_like</d:literal></d:like></d:where>'
    '<d:orderby><d:order><d:prop><d:getlastmodified/></d:prop><d:descending/>'
    '</d:order></d:orderby>'
    '<d:limit><d:nresults>$_mostFiles</d:nresults></d:limit>'
    '</d:basicsearch></d:searchrequest>';
