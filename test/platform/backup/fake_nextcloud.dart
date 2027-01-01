// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:jolokilo/platform/backup/backup_place.dart';

/// A certificate for `localhost` and 127.0.0.1 that nobody signed, made anew
/// for each run. Needs openssl. With it, the tests of Flutter let real
/// connections through.
final class ThrowawayCertificate {
  ThrowawayCertificate._(this.certificate, this.key);

  static Future<ThrowawayCertificate> make(
    Directory folder, {
    String names = 'DNS:localhost,IP:127.0.0.1',
  }) async {
    HttpOverrides.global = null;
    final at = await folder.createTemp('certificate');
    final certificate = '${at.path}/certificate.pem';
    final key = '${at.path}/key.pem';
    final made = await Process.run('openssl', [
      ...['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '2'],
      ...['-subj', '/CN=localhost', '-keyout', key, '-out', certificate],
      ...['-addext', 'subjectAltName=$names'],
    ]);
    if (made.exitCode != 0) throw StateError('openssl: ${made.stderr}');
    return ThrowawayCertificate._(certificate, key);
  }

  final String certificate;
  final String key;

  SecurityContext get forServer => SecurityContext()
    ..useCertificateChain(certificate)
    ..usePrivateKey(key);

  /// Trusts this certificate and no other one.
  HttpClient client() => HttpClient(
    context: SecurityContext()..setTrustedCertificates(certificate),
  );
}

final class CloudFile {
  CloudFile(this.bytes, this.changed);
  CloudFile.folder(this.changed) : bytes = null;

  final List<int>? bytes;
  DateTime changed;
  bool get isFolder => bytes == null;
}

/// A Nextcloud on this computer that behaves as its documentation says, as far
/// as the app uses it. [fault] makes it misbehave.
final class FakeNextcloud {
  FakeNextcloud._(this._server, this.root);

  static Future<FakeNextcloud> start(
    ThrowawayCertificate certificate, {
    String root = '',
  }) async {
    final server = await HttpServer.bindSecure(
      InternetAddress.loopbackIPv4,
      0,
      certificate.forServer,
    );
    final cloud = FakeNextcloud._(server, root);
    server.listen(cloud._answer, onError: (_) {});
    return cloud;
  }

  final HttpServer _server;

  /// Where it is installed, such as `/nextcloud`.
  final String root;

  static const loginName = 'sam@example.org';
  static const password = 'its-app-password';
  static const token = 'its+poll/token=';

  /// The user's name on the server. The default has signs that have to be
  /// written differently in an address.
  String user = 'sam ü&%41';

  int get port => _server.port;
  String get address => 'https://localhost:$port$root';

  /// What it calls itself in its answers.
  late String ownAddress = address;

  /// Whether the user has agreed in the browser.
  var hasAgreed = false;
  var _passwordGiven = false;
  var isPasswordValid = true;

  /// How many bytes of files the app has fetched.
  var bytesFetched = 0;

  /// A real one never gives the same token or password twice.
  var _round = 0;
  String _ofRound(String text) => _round == 0 ? text : '$text-$_round';

  /// Nobody is signed in any more, and the next sign-in waits for its yes.
  void forgetSignIn() {
    _round++;
    hasAgreed = false;
    _passwordGiven = false;
    isPasswordValid = true;
  }

  /// What is in the user's files, by path.
  final files = <String, CloudFile>{};

  /// What the user may do in a folder, by its path, as Nextcloud says it. For
  /// what is not named here: everything, as in folders of one's own.
  final rights = <String, String>{};
  static const _allRights = 'RGDNVCK';

  /// As in a share with some of the rights.
  static const onlyReading = 'SG';
  static const onlyAdding = 'SGCK';
  static const withoutDeleting = 'SGNVCK';

  /// "Allow filesystem access" of the app's password.
  var allowsFiles = true;

  /// Nextcloud's own search; an older or a strange server may have none.
  var canSearch = true;

  String _rightsOf(String path) {
    var at = path;
    while (at.isNotEmpty) {
      if (rights[at] case final found?) return found;
      at = at.contains('/') ? at.substring(0, at.lastIndexOf('/')) : '';
    }
    return _allRights;
  }

  bool _may(String path, String right) => _rightsOf(path).contains(right);

  /// Makes the folder [path] and all it lies in.
  void makeFolder(String path) {
    final parts = path.split('/');
    for (var i = 1; i <= parts.length; i++) {
      files.putIfAbsent(
        parts.take(i).join('/'),
        () => CloudFile.folder(DateTime.now()),
      );
    }
  }

  /// As somebody does on the web page: everything in it comes along.
  void rename(String from, String to) {
    for (final path in [...files.keys]) {
      if (path == from || path.startsWith('$from/')) {
        files[to + path.substring(from.length)] = files.remove(path)!;
      }
    }
  }

  /// Every question as `METHOD path`, decoded.
  final log = <String>[];

  /// What came with each question.
  final authorizations = <String?>[];
  final userAgents = <String?>{};

  /// Runs before the normal answer; true if it has answered itself.
  Future<bool> Function(HttpRequest request)? fault;

  /// Whether something before it packs answers though nobody asked for it.
  var packsAlways = false;

  /// The prefix of WebDAV's names in the answers.
  String prefix = 'd';

  Future<void> close() async {
    await _server.close(force: true);
    if (listedOthers.isNotEmpty) {
      throw StateError(
        'The app listed folders that are not its own: '
        '$listedOthers',
      );
    }
  }

  /// Folders whose content the app asked for, though they are not its own. Not
  /// one may be among them in any test: [close] looks.
  final listedOthers = <String>[];

  /// The one the app makes, or one with its backups, whatever its name.
  bool _isOwn(String path) =>
      path.split('/').last == 'Jolokilo' ||
      files.keys.any(
        (it) =>
            it.startsWith('$path/') &&
            backupName.hasMatch(it.substring(path.length + 1)),
      );

  Future<void> _answer(HttpRequest request) async {
    try {
      request.response.done.ignore();
      final path = Uri.decodeFull(request.uri.path);
      log.add('${request.method} $path');
      authorizations.add(request.headers.value('authorization'));
      userAgents.add(request.headers.value('user-agent'));
      if (await fault?.call(request) ?? false) return;
      var out = <int>[];
      final status = await _normal(request, out);
      // As its middleware for JSON and its plugin for lists do.
      final asked = request.headers.value('accept-encoding') ?? '';
      final isText =
          status == 207 ||
          status == 200 && request.method != 'GET' ||
          status == 200 && request.uri.path.contains('/ocs/');
      if (isText && out.isNotEmpty && (asked.contains('gzip') || packsAlways)) {
        out = gzip.encode(out);
        request.response.headers.set('content-encoding', 'gzip');
      }
      request.response
        ..statusCode = status
        ..headers.date = DateTime.now()
        ..contentLength = out.length
        ..add(out);
      await request.response.close();
    } on Exception {
      // The app went away.
    }
  }

  Future<int> _normal(HttpRequest request, List<int> out) async {
    final method = request.method;
    final path = request.uri.path;
    if (!path.startsWith('$root/')) return 404;
    final body = method == 'PUT' ? null : await utf8.decodeStream(request);
    switch ('$method ${path.substring(root.length)}') {
      case 'POST /index.php/login/v2':
        _json(out, {
          'poll': {
            'token': _ofRound(token),
            'endpoint': '$ownAddress/login/v2/poll',
          },
          'login': '$ownAddress/login/v2/flow/abc',
        });
        return 200;
      case 'POST /login/v2/poll':
        if (Uri.splitQueryString(body!)['token'] != _ofRound(token) ||
            !hasAgreed ||
            _passwordGiven) {
          _json(out, const <Object>[]);
          return 404;
        }
        _passwordGiven = true;
        _json(out, {
          'server': ownAddress,
          'loginName': loginName,
          'appPassword': _ofRound(password),
        });
        return 200;
    }
    final right = base64.encode(
      utf8.encode('$loginName:${_ofRound(password)}'),
    );
    if (!isPasswordValid ||
        request.headers.value('authorization') != 'Basic $right') {
      request.response.headers.set(
        'www-authenticate',
        'Basic realm="Nextcloud"',
      );
      return 401;
    }
    if (path.startsWith('$root/ocs/')) {
      if (request.headers.value('ocs-apirequest') != 'true') return 412;
      switch ('$method ${path.substring(root.length)}') {
        case 'GET /ocs/v1.php/cloud/user':
          _json(out, {
            'ocs': {
              'meta': {'status': 'ok', 'statuscode': 100, 'message': 'OK'},
              'data': {'id': user, 'display-name': 'Sam'},
            },
          });
          return 200;
        case 'DELETE /ocs/v2.php/core/apppassword':
          isPasswordValid = false;
          _json(out, {
            'ocs': {
              'meta': {'status': 'ok', 'statuscode': 200, 'message': 'OK'},
              'data': <Object>[],
            },
          });
          return 200;
      }
      return 404;
    }
    return _dav(request, out, body ?? '');
  }

  static void _json(List<int> out, Object json) =>
      out.addAll(utf8.encode(jsonEncode(json)));

  /// The path below the user's files, or null if it is not there.
  String? _below(Uri uri) {
    final parts = [...uri.pathSegments];
    if (parts.last.isEmpty) parts.removeLast();
    final home = [
      ...root.split('/').skip(1),
      ...['remote.php', 'dav', 'files', user],
    ];
    if (parts.length < home.length) return null;
    for (var i = 0; i < home.length; i++) {
      if (parts[i] != home[i]) return null;
    }
    return parts.skip(home.length).join('/');
  }

  Future<int> _dav(HttpRequest request, List<int> out, String body) async {
    if (request.method == 'SEARCH') return _search(request.uri, body, out);
    final path = _below(request.uri);
    if (path == null) return 404;
    if (!allowsFiles) {
      // As it is then: an empty home where nothing may be made.
      if (path.isNotEmpty) return request.method == 'MKCOL' ? 403 : 404;
    }
    final there = path.isEmpty ? _home : files[path];
    final parent = path.contains('/')
        ? path.substring(0, path.lastIndexOf('/'))
        : null;
    final hasParent = parent == null || (files[parent]?.isFolder ?? false);
    final isBadName = path
        .split('/')
        .any(
          (it) =>
              it.contains(RegExp(r'[\\\x00-\x1f]')) ||
              it.toLowerCase().endsWith('.filepart') ||
              it.toLowerCase() == '.htaccess' ||
              utf8.encode(it).length > 250,
        );
    switch (request.method) {
      case 'PROPFIND':
        if (isBadName) return 400;
        if (there == null) return 404;
        final listsIt = request.headers.value('depth') != '0';
        if (listsIt && there.isFolder && !_isOwn(path)) listedOthers.add(path);
        final inside = listsIt
            ? [
                for (final it in files.keys)
                  if (path.isEmpty
                      ? !it.contains('/')
                      : it.startsWith('$path/') &&
                            !it.substring(path.length + 1).contains('/'))
                    it,
              ]
            : const <String>[];
        request.response.headers.contentType = ContentType(
          'application',
          'xml',
          charset: 'utf-8',
        );
        out.addAll(utf8.encode(multistatus([path, ...inside])));
        return 207;
      case 'MKCOL':
        if (there != null) return 405;
        if (!hasParent) return 409;
        if (isBadName) return 400;
        if (!_may(parent ?? '', 'C')) return 403;
        files[path] = CloudFile.folder(DateTime.now());
        return 201;
      case 'PUT':
        if (path.toLowerCase().endsWith('.part')) return 400;
        if (request.headers.value('if-none-match') == '*' && there != null) {
          return 412;
        }
        // As it is today; 409 before.
        if (!hasParent) return 404;
        if (!_may(path, 'C')) {
          await request.drain<void>();
          return 403;
        }
        final bytes = <int>[];
        await request.forEach(bytes.addAll);
        if (bytes.length != request.contentLength) return 400;
        files[path] = CloudFile(bytes, DateTime.now());
        return there == null ? 201 : 204;
      case 'GET':
        if (there == null) return 404;
        if (there.isFolder) return 501;
        out.addAll(there.bytes!);
        bytesFetched += there.bytes!.length;
        return 200;
      case 'DELETE':
        if (there == null) return 404;
        if (!_may(path, 'D')) return 403;
        files.removeWhere((it, _) => it == path || it.startsWith('$path/'));
        return 204;
      case 'MOVE':
        if (there == null) return 404;
        if (!_may(path, 'D') || !_may(path, 'V')) return 403;
        final to = Uri.parse(request.headers.value('destination')!);
        if (to.authority != 'localhost:$port' &&
            to.authority != Uri.parse(ownAddress).authority) {
          return 502;
        }
        final target = _below(to)!;
        final isTaken = files.containsKey(target);
        if (isTaken && request.headers.value('overwrite') == 'F') return 412;
        files[target] = files.remove(path)!;
        return isTaken ? 204 : 201;
    }
    return 501;
  }

  static final _home = CloudFile.folder(DateTime.now());

  /// Files and folders whose name is like the pattern, as databases do it: `_`
  /// is any sign, `%` any number of them, and capitals make no difference.
  int _search(Uri uri, String question, List<int> out) {
    if (!canSearch || uri.path != '$root/remote.php/dav/') return 501;
    questions.add(question);
    String plain(String text) => text
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
    String said(String tag) =>
        plain(RegExp('<d:$tag>(.*)</d:$tag>').firstMatch(question)![1]!);
    // As it stands there: a real one does not decode it.
    final scope = plain(
      RegExp('<d:scope><d:href>(.*)</d:href>').firstMatch(question)![1]!,
    ).split('/');
    if (scope.length < 3 || scope[1] != 'files' || scope[2] != user) return 404;
    final folder = scope.skip(3).join('/');
    final there = folder.isEmpty ? _home : files[folder];
    if (there == null) return 404;
    if (!there.isFolder) return 500;
    final like = RegExp(
      '^${said('literal').replaceAllMapped(RegExp(r'\\(.)|(%)|(_)|([^\\%_])'), (it) => it[2] != null
          ? '.*'
          : it[3] != null
          ? '.'
          : RegExp.escape(it[1] ?? it[4]!))}\$',
      caseSensitive: false,
    );
    final most = int.parse(said('nresults'));
    final onlyFolders = question.contains('<d:is-collection/>');
    final found = [
      if (allowsFiles)
        for (final MapEntry(key: path, value: file) in files.entries)
          if ((folder.isEmpty || path.startsWith('$folder/')) &&
              (file.isFolder || !onlyFolders) &&
              like.hasMatch(path.split('/').last))
            path,
    ]..sort((a, b) => files[b]!.changed.compareTo(files[a]!.changed));
    searched = [...found.take(most)];
    out.addAll(utf8.encode(multistatus(searched)));
    return 207;
  }

  /// Every search, as the app sent it.
  final questions = <String>[];

  /// What the last search has told the app.
  var searched = <String>[];

  /// The answer to a PROPFIND as Nextcloud writes it.
  String multistatus(List<String> paths) {
    final p = prefix.isEmpty ? '' : '$prefix:';
    final uses = prefix.isEmpty ? 'xmlns' : 'xmlns:$prefix';
    final text = StringBuffer(
      '<?xml version="1.0"?>\n<${p}multistatus $uses="DAV:" '
      'xmlns:s="http://sabredav.org/ns" xmlns:oc="http://owncloud.org/ns">',
    );
    for (final path in paths) {
      final file = path.isEmpty ? _home : files[path]!;
      final href = [
        ...root.split('/'),
        ...['remote.php', 'dav', 'files', user],
        if (path.isNotEmpty) ...path.split('/'),
        if (file.isFolder) '',
      ].map(Uri.encodeComponent).join('/');
      final date = HttpDate.format(file.changed);
      final inside = !allowsFiles && path.isEmpty ? 'MG' : _rightsOf(path);
      // A share itself may always be deleted, which means to leave it. Only the
      // sum says what may be done in it.
      final may = rights.containsKey(path) && !inside.contains('D')
          ? '${inside}D'
          : inside;
      final sum = [
        for (final (letter, worth) in [('G', 1), ('V', 2), ('C', 4), ('D', 8)])
          if (inside.contains(letter)) worth,
      ].reduce((a, b) => a + b);
      const space = 'http://open-collaboration-services.org/ns';
      final shown =
          '<oc:permissions>$may</oc:permissions>'
          '<x1:share-permissions xmlns:x1="$space">$sum</x1:share-permissions>';
      text.write(
        file.isFolder
            ? '<${p}response><${p}href>$href</${p}href><${p}propstat><${p}prop>'
                  '<${p}resourcetype><${p}collection/></${p}resourcetype>'
                  '<${p}getlastmodified>$date</${p}getlastmodified>$shown'
                  '</${p}prop>'
                  '<${p}status>HTTP/1.1 200 OK</${p}status></${p}propstat>'
                  '<${p}propstat><${p}prop><${p}getcontentlength/></${p}prop>'
                  '<${p}status>HTTP/1.1 404 Not Found</${p}status>'
                  '</${p}propstat></${p}response>'
            : '<${p}response><${p}href>$href</${p}href><${p}propstat><${p}prop>'
                  '<${p}resourcetype/><${p}getcontentlength>'
                  '${file.bytes!.length}</${p}getcontentlength>'
                  // A file never has the right to make something in it.
                  '<${p}getlastmodified>$date</${p}getlastmodified>'
                  '${shown.replaceAll(RegExp('[CK](?=[A-Z]*</oc:perm)'), '')}'
                  '</${p}prop>'
                  '<${p}status>HTTP/1.1 200 OK</${p}status></${p}propstat>'
                  '</${p}response>',
      );
    }
    return '$text</${p}multistatus>';
  }
}

/// Answers every question with [status], whatever it was.
Future<bool> Function(HttpRequest) always(
  int status, {
  Map<String, String> headers = const {},
  String body = '',
}) => (request) async {
  await request.drain<void>();
  final response = request.response..statusCode = status;
  headers.forEach(response.headers.set);
  response.write(body);
  await response.close();
  return true;
};

/// Answers [status] with a few bytes that unpack to 100 MB.
Future<bool> Function(HttpRequest) bomb(int status) => (request) async {
  await request.drain<void>();
  request.response
    ..statusCode = status
    ..headers.set('content-encoding', 'gzip')
    ..add(_bomb);
  await request.response.close();
  return true;
};
final _bomb = gzip.encode(Uint8List(100 * 1000 * 1000));

/// Breaks the connection off after [sent].
Future<void> cutOff(HttpRequest request, [String sent = '']) async {
  final socket = await request.response.detachSocket(writeHeaders: false);
  socket.write(sent);
  await socket.flush();
  socket.destroy();
}
