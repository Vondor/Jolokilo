// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'nextcloud_address.dart';
import 'nextcloud_connection.dart';
import 'nextcloud_sign_in.dart';
import 'nextcloud_xml.dart';

/// What `backupName` takes, in the words of the server: `_` is any sign and `%`
/// any number of them, and small and capital letters are the same.
const likeBackups = 'jolokilo-____-__-__-__.__-________-%.jolokilo';

/// A pattern for [name] itself. The server makes no difference between small
/// and capital letters, some servers only for those of English.
String likeName(String name) =>
    name.replaceAllMapped(RegExp(r'[\\%_]'), (it) => '\\${it[0]}');

/// Asks for the files in the [folder] of the user, and in all folders in there,
/// whose names are like [pattern], or with [folders] for those folders. The
/// newest first, so that the limit of [most] leaves out only old ones.
///
/// The server compares the names, so nothing about any other file comes back:
/// this is why the app never lists a folder that is not its own. What is in the
/// trash is not among them. As in Nextcloud's manual for developers.
///
/// An answer without files is one that says why not.
Future<({int status, List<DavEntry> found})> searchNextcloud(
  NextcloudConnection connection,
  NextcloudAccount account, {
  required String pattern,
  required int most,
  List<String> folder = const [],
  bool folders = false,
}) async {
  final at = addressOf(account.server, ['remote.php', 'dav', '']);
  const escape = HtmlEscape(HtmlEscapeMode.element);
  // Not with `%20` and the like, as everywhere else: Nextcloud takes a scope as
  // it stands here. Escaped, nothing in it can be a part of the question.
  final scope = escape.convert(['files', account.userId, ...folder].join('/'));
  final like =
      '<d:like><d:prop><d:displayname/></d:prop>'
      '<d:literal>${escape.convert(pattern)}</d:literal></d:like>';
  final answer = await connection.ask(
    'SEARCH',
    at,
    headers: const {
      HttpHeaders.contentTypeHeader: 'application/xml; charset=utf-8',
    },
    body: utf8.encode(
      '<?xml version="1.0" encoding="UTF-8"?>'
      '<d:searchrequest xmlns:d="DAV:"><d:basicsearch>'
      '<d:select><d:prop><d:resourcetype/><d:getcontentlength/>'
      '<d:getlastmodified/></d:prop></d:select>'
      '<d:from><d:scope><d:href>/$scope</d:href>'
      '<d:depth>infinity</d:depth></d:scope></d:from>'
      '<d:where>'
      '${folders ? '<d:and>$like<d:is-collection/></d:and>' : like}'
      '</d:where>'
      '<d:orderby><d:order><d:prop><d:getlastmodified/></d:prop>'
      '<d:descending/></d:order></d:orderby>'
      '<d:limit><d:nresults>$most</d:nresults></d:limit>'
      '</d:basicsearch></d:searchrequest>',
    ),
    most: 4 * 1024 * 1024,
  );
  return (
    status: answer.status,
    found: answer.status == HttpStatus.multiStatus
        ? readDavEntries(answer.body, at)
        : const <DavEntry>[],
  );
}
