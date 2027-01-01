// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The privacy policy says: the app goes online only for a backup into one's
/// own Nextcloud, and only to its address. Since the app has the permission for
/// the internet (D-066), nothing else stops another part from doing so. This
/// looks for every way the code of the app could take. What a package does is
/// not seen here.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ways of Dart and Flutter to open a connection or to get something through
/// one.
final _inDart = RegExp(
  r'\b(Http(Client|Server|Overrides)|\w*Socket|RawDatagram\w*|'
  r'InternetAddress|NetworkInterface|NetworkImage|NetworkAssetBundle|'
  r'Image\.network|FadeInImage|EventSource|HttpRequest)\b|'
  r'dart:(html|js|js_interop|ffi|_http)|'
  r'package:(http|dio|web|web_socket_channel|url_launcher)[/_]',
);

/// The same for Android. `android.net.Uri` is only an address.
final _inKotlin = RegExp(
  r'java\.net|javax\.net|android\.net\.(?!Uri\b)|android\.webkit|'
  r'DownloadManager|\b(URL|Socket|WebView|HttpURLConnection|HttpEngine)\(|'
  r'okhttp|java\.nio\.channels\.\w*Socket',
);

Iterable<File> _files(String folder, String ending) =>
    Directory(folder)
        .listSync(recursive: true)
        .whereType<File>()
        .where((it) => it.path.endsWith(ending));

/// The code without what is only said about it.
String _code(File file) => file
    .readAsLinesSync()
    .where((it) => !RegExp(r'^\s*(//|\*|/\*)').hasMatch(it))
    .join('\n');

void main() {
  bool mayConnect(File it) =>
      it.path.startsWith('lib/platform/backup/nextcloud');

  test('only the files for the Nextcloud open connections', () {
    final files = _files('lib', '.dart').toList();
    expect(files.length, greaterThan(200));
    expect([
      for (final it in files)
        if (!mayConnect(it) && _inDart.hasMatch(_code(it))) it.path,
    ], isEmpty);
    // It does find them.
    expect([
      for (final it in files)
        if (mayConnect(it) && _inDart.hasMatch(_code(it))) it.path,
    ], contains('lib/platform/backup/nextcloud_connection.dart'));
  });

  test('nothing else uses that connection directly', () {
    expect([
      for (final it in _files('lib', '.dart'))
        if (!mayConnect(it) && _code(it).contains('nextcloud_connection.dart'))
          it.path,
    ], isEmpty);
  });

  test('the Android side opens none', () {
    final files = _files('android/app/src/main', '.kt').toList();
    expect(files, isNotEmpty);
    expect([
      for (final it in files)
        if (_inKotlin.hasMatch(_code(it))) it.path,
    ], isEmpty);
  });
}
