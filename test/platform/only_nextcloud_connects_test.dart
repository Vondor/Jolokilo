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
  // Code from elsewhere, and other programs of the phone.
  r'\bIsolate\.spawnUri|\bProcess\.(run|runSync|start)\b',
);

/// What the app may use. A new one is a decision (AGENTS.md §3.2), also about
/// whether it can go online.
const _packages = {'cryptography', 'flutter', 'intl', 'material_ui', 'sqflite'};
final _import = RegExp(
  r"""^\s*(?:import|export)\s+['"]package:(\w+)/""",
  multiLine: true,
);

/// The same for Android. `android.net.Uri` is only an address.
final _inKotlin = RegExp(
  r'java\.net|javax\.net|android\.net\.(?!Uri\b)|android\.webkit|'
  r'DownloadManager|\b(URL|Socket|WebView|HttpURLConnection|HttpEngine)\(|'
  r'ProcessBuilder|getRuntime\(|okhttp|java\.nio\.channels\.\w*Socket',
);

Iterable<File> _files(String folder, String ending) =>
    Directory(folder)
        .listSync(recursive: true)
        .whereType<File>()
        .where((it) => it.path.endsWith(ending));

/// The code without what is only said about it. What follows such a remark in
/// its line is code. In doubt something is left in, so that it is looked at.
String _code(String text) => text
    .replaceAll(RegExp(r'^[ \t]*/\*[\s\S]*?\*/', multiLine: true), '')
    .replaceAll(RegExp(r'^[ \t]*//.*$', multiLine: true), '');
String _codeIn(File file) => _code(file.readAsStringSync());

void main() {
  bool mayConnect(File it) =>
      it.path.startsWith('lib/platform/backup/nextcloud');

  test('only the files for the Nextcloud open connections', () {
    final files = _files('lib', '.dart').toList();
    expect(files.length, greaterThan(200));
    expect([
      for (final it in files)
        if (!mayConnect(it) && _inDart.hasMatch(_codeIn(it))) it.path,
    ], isEmpty);
    // It does find them.
    expect([
      for (final it in files)
        if (mayConnect(it) && _inDart.hasMatch(_codeIn(it))) it.path,
    ], contains('lib/platform/backup/nextcloud_connection.dart'));
  });

  test('nothing else uses that connection or the folder there directly', () {
    final direct = RegExp(
      r'nextcloud_(connection|folder)\.dart|\bNextcloud(Connection|Folder)\b',
    );
    expect([
      for (final it in _files('lib', '.dart'))
        if (!mayConnect(it) && direct.hasMatch(_codeIn(it))) it.path,
    ], isEmpty);
  });

  test('no package that is not on the list', () {
    final used = {
      for (final it in _files('lib', '.dart'))
        for (final found in _import.allMatches(_codeIn(it))) found[1]!,
    };
    expect(used.difference(_packages), isEmpty);
    expect(used, contains('sqflite'));
  });

  test('remarks are left out, and nothing that stands beside them', () {
    for (final remark in [
      '// HttpClient()',
      '  /// A [Socket]',
      '/* HttpClient() */',
      '/**\n * Socket\n */',
    ]) {
      expect(_inDart.hasMatch(_code(remark)), isFalse, reason: remark);
    }
    for (final code in [
      '/* */ HttpClient();',
      '/**\n * why\n */ HttpClient();',
      'final a = 1; /* */ HttpClient();',
      '  * HttpClient().hashCode',
      "Isolate.spawnUri(Uri.parse('https://example.org'), [], null);",
      "Process.run('curl', []);",
      "await Process.start('curl', []);",
    ]) {
      expect(_inDart.hasMatch(_code(code)), isTrue, reason: code);
    }
  });

  test('the Android side opens none', () {
    final files = _files('android/app/src/main', '.kt').toList();
    expect(files, isNotEmpty);
    expect([
      for (final it in files)
        if (_inKotlin.hasMatch(_codeIn(it))) it.path,
    ], isEmpty);
  });
}
