// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/platform/backup/key_store.dart';
import 'package:jolokilo/platform/backup/nextcloud_access.dart';
import 'package:jolokilo/platform/backup/nextcloud_path.dart';
import 'package:jolokilo/platform/backup/nextcloud_sign_in.dart';
import 'package:jolokilo/platform/backup/phone_browser.dart';

import '../platform/backup/fake_nextcloud.dart';

/// Somebody's Nextcloud at `cloud.example.org`, which is a server on this
/// computer, with the browser and the secret storage of a phone.
final class CloudOfTest implements PhoneBrowser {
  CloudOfTest._(this.server, this._certificate);

  static const host = 'cloud.example.org';

  /// The certificate takes a moment: make it once for all tests of a file.
  static Future<ThrowawayCertificate> certificate(Directory folder) =>
      ThrowawayCertificate.make(folder);

  static Future<CloudOfTest> start(ThrowawayCertificate certificate) async =>
      CloudOfTest._(
        await FakeNextcloud.start(certificate)
          ..ownAddress = 'https://$host',
        certificate,
      );

  final FakeNextcloud server;
  final ThrowawayCertificate _certificate;
  final secrets = MemoryKeyStore();

  /// How often the browser was opened.
  var opened = 0;

  /// What the user does there.
  void Function()? inBrowser;

  /// False if there is none.
  var hasBrowser = true;

  @override
  Future<bool> open(Uri page) async {
    if (!hasBrowser) return false;
    opened++;
    inBrowser?.call();
    return true;
  }

  /// Every connection of the app, also one that failed.
  var connections = 0;

  final _clients = <HttpClient>[];

  HttpClient _client() {
    final client =
        HttpClient(
            context: SecurityContext()
              ..setTrustedCertificates(_certificate.certificate),
          )
          // Not the one of the computer.
          ..findProxy = ((_) => 'DIRECT')
          ..connectionFactory = (uri, _, _) async {
            connections++;
            if (uri.host != host) throw const SocketException('No such host');
            return _connect();
          };
    _clients.add(client);
    return client;
  }

  /// Under way just now. To close a client then is an error that nobody can
  /// catch, and it would fail a test that is over: see [close].
  var _connecting = 0;
  var _isOver = false;

  Future<ConnectionTask<Socket>> _connect() async {
    if (_isOver) {
      return ConnectionTask.fromSocket(Completer<Socket>().future, () {});
    }
    _connecting++;
    final ConnectionTask<Socket> task;
    try {
      task = await SecureSocket.startConnect(
        InternetAddress.loopbackIPv4,
        server.port,
        context: SecurityContext()
          ..setTrustedCertificates(_certificate.certificate),
      );
    } catch (_) {
      _connecting--;
      rethrow;
    }
    task.socket.whenComplete(() => _connecting--).ignore();
    // Not its own way to cancel, for the same reason.
    return ConnectionTask.fromSocket(task.socket, () {});
  }

  /// As `main` makes it. [restart] makes a new one.
  late NextcloudAccess access = _access();

  NextcloudAccess _access() => NextcloudAccess(
    store: secrets,
    browser: this,
    newClient: _client,
    signIn: NextcloudSignIn(
      newClient: _client,
      askEvery: const Duration(milliseconds: 20),
      tryUserFor: const Duration(seconds: 1),
    ),
  );

  /// Android ended the app: only what is stored is left.
  void restart() {
    endConnections();
    access = _access();
  }

  void endConnections() {
    for (final it in _clients) {
      it.close(force: true);
    }
    _clients.clear();
  }

  /// Signed in since earlier.
  void signIn({
    List<String> remains = const [],
    String folder = nextcloudFolderName,
    bool isKnown = false,
  }) => secrets.content = utf8.encode(
    jsonEncode({
      'account': {
        ...NextcloudAccount(
          server: Uri.parse('https://$host'),
          loginName: FakeNextcloud.loginName,
          userId: server.user,
          appPassword: FakeNextcloud.password,
        ).toJson(),
        'folder': folder,
        if (isKnown) 'known': true,
      },
      if (remains.isNotEmpty) 'remains': remains,
    }),
  );

  /// The user has agreed in the browser.
  void agree() => server.hasAgreed = true;

  /// As without a network.
  void goAway() => server.fault = (request) async {
    await cutOff(request);
    return true;
  };

  void comeBack() => server.fault = null;

  /// A backup as the app names it.
  void put(Moment made, int number, String series, List<int> bytes) {
    final day = made.utc
        .add(Duration(minutes: made.offsetMinutes))
        .toIso8601String();
    putFile(
      'jolokilo-${day.substring(0, 10)}-${day.substring(11, 13)}.'
      '${day.substring(14, 16)}-${series.substring(0, 8)}-$number.jolokilo',
      bytes,
    );
  }

  void putFile(String name, List<int> bytes) {
    final now = DateTime.now();
    server.files.putIfAbsent('Jolokilo', () => CloudFile.folder(now));
    server.files['Jolokilo/$name'] = CloudFile(bytes, now);
  }

  List<String> get names => [
    for (final it in server.files.keys)
      if (it.startsWith('Jolokilo/')) it.substring('Jolokilo/'.length),
  ];

  Future<void> close() async {
    _isOver = true;
    for (var i = 0; i < 400 && _connecting > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    // Not awaited: it may wait for the made-up time of a test that is over.
    unawaited(access.cancel());
    endConnections();
    await server.close();
  }
}

/// The secret storage of a phone, without the phone.
final class MemoryKeyStore implements KeyStore {
  Uint8List? content;

  @override
  Future<Uint8List?> read() async => content;
  @override
  Future<void> write(Uint8List key) async => content = key;
  @override
  Future<void> clear() async => content = null;
  @override
  Future<String> composed(String text) async => text;
}
