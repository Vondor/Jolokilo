// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'backup_place.dart';
import 'nextcloud_address.dart';

/// Why there is no answer that can be used.
enum NetTrouble {
  /// No network, no such server, cut off, or too slow.
  offline,

  /// The server can't prove who it is, or it does not speak https.
  untrusted,

  /// The server sends us somewhere else. We never go there.
  moved,

  /// Too much, or not what was asked for.
  strange,
}

final class NetProblem implements Exception {
  const NetProblem(this.trouble, [this.status]);

  final NetTrouble trouble;

  /// What the server had said before it went wrong, if anything.
  final int? status;

  /// Without the cause: Dart's own errors name the server.
  @override
  String toString() => 'NetProblem: ${trouble.name} ${status ?? ''}';
}

typedef NetAnswer = ({int status, List<int> body, String? date});

/// How long to wait.
final class NetLimits {
  const NetLimits({
    this.silence = const Duration(seconds: 60),
    this.answer = const Duration(seconds: 90),
    this.perMegabyte = const Duration(seconds: 10),
  });

  /// Without a single byte moving.
  final Duration silence;

  /// For a whole question and its answer, without the file in it.
  final Duration answer;

  /// For the file, on top of [answer].
  final Duration perMegabyte;
}

/// Talks to one server over https, and only to this one. Redirects are never
/// followed, and a certificate that Android does not trust is refused.
///
/// After a [NetProblem] of the kind [NetTrouble.offline] it may be closed:
/// make a new one.
final class NextcloudConnection {
  NextcloudConnection(
    this._server, {
    String? loginName,
    String? password,
    HttpClient Function()? newClient,
    this._limits = const NetLimits(),
  }) : _authorization = password == null
           ? null
           : 'Basic ${base64.encode(utf8.encode('$loginName:$password'))}',
       _client = (newClient ?? HttpClient.new)() {
    _client
      // Nextcloud shows this as the name of the app password.
      ..userAgent = 'Jolokilo'
      ..connectionTimeout = const Duration(seconds: 20)
      ..idleTimeout = const Duration(seconds: 10)
      // Otherwise a small answer could become a huge one.
      ..autoUncompress = false;
    _closed.future.ignore();
  }

  final Uri _server;
  final String? _authorization;
  final HttpClient _client;
  final NetLimits _limits;
  final _closed = Completer<Never>();

  /// Ends everything that still runs with [NetTrouble.offline].
  void close() {
    _client.close(force: true);
    if (!_closed.isCompleted) {
      _closed.completeError(const NetProblem(NetTrouble.offline));
    }
  }

  /// Sends [body] or the first [bytes] of [file] and gives back the whole
  /// answer, which must not be longer than [most] bytes.
  Future<NetAnswer> ask(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int> body = const [],
    File? file,
    int bytes = 0,
    int most = 64 * 1024,
  }) => _limited(bytes, (alive) async {
    final response = await _send(method, uri, headers, (request) async {
      if (file == null) {
        request
          ..contentLength = body.length
          ..add(body);
      } else {
        request.contentLength = bytes;
        await request.addStream(
          file.openRead(0, bytes).map((part) {
            alive();
            return part;
          }),
        );
      }
    });
    alive();
    final status = response.statusCode;
    try {
      if (response.contentLength > most) {
        throw const NetProblem(NetTrouble.strange);
      }
      final answer = BytesBuilder(copy: false);
      await for (final part in response) {
        alive();
        if (answer.length + part.length > most) {
          throw const NetProblem(NetTrouble.strange);
        }
        answer.add(part);
      }
      return (
        status: status,
        body: answer.takeBytes(),
        date: response.headers.value(HttpHeaders.dateHeader),
      );
    } catch (error) {
      throw NetProblem(_troubleOf(error), status);
    }
  });

  /// Writes the file at [uri] to [to] bit by bit and gives back the status.
  /// Nothing is written unless that is 200. Whatever is there after an
  /// exception is for the caller to remove.
  ///
  /// [size] is asked if the server does not say how long the file is, because
  /// a file that was cut off would not be noticed then. Throws a
  /// [FileSystemException] if the phone can't store it.
  Future<int> download(
    Uri uri,
    File to, {
    required Future<int> Function() size,
    required int most,
  }) => _limited(most, (alive) async {
    final response = await _send('GET', uri, const {}, (_) async {});
    final status = response.statusCode;
    if (status != HttpStatus.ok) return status;
    final expected = response.contentLength >= 0
        ? response.contentLength
        : await size();
    if (expected > most) throw const NetProblem(NetTrouble.strange);
    alive();
    final file = await to.open(mode: FileMode.writeOnly);
    try {
      var received = 0;
      await for (final part in response) {
        alive();
        received += part.length;
        if (received > expected) throw const NetProblem(NetTrouble.strange);
        await file.writeFrom(part);
      }
      if (received != expected) throw const NetProblem(NetTrouble.offline);
      await file.flush();
    } finally {
      await file.close();
    }
    return status;
  });

  Future<HttpClientResponse> _send(
    String method,
    Uri uri,
    Map<String, String> headers,
    Future<void> Function(HttpClientRequest request) write,
  ) async {
    if (!isSameServer(uri, _server)) {
      throw const NetProblem(NetTrouble.strange);
    }
    final request = await _client.openUrl(method, uri);
    // Its error comes through the other futures, too.
    request.done.ignore();
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    if (_authorization case final value?) {
      request.headers.set(HttpHeaders.authorizationHeader, value);
    }
    HttpClientResponse response;
    try {
      await write(request);
      response = await request.close();
    } on FileSystemException {
      request.abort();
      rethrow;
    }
    if (response.statusCode ~/ 100 == 3) {
      throw NetProblem(NetTrouble.moved, response.statusCode);
    }
    final packed = response.headers.value(HttpHeaders.contentEncodingHeader);
    if (packed != null && packed.toLowerCase() != 'identity') {
      throw NetProblem(NetTrouble.strange, response.statusCode);
    }
    return response;
  }

  /// Runs [act], which calls `alive` whenever something moved. Nothing but a
  /// [NetProblem], a [FileSystemException] or what `size` of [download] throws
  /// as a [PlaceException] comes out.
  Future<R> _limited<R>(
    int bytes,
    Future<R> Function(void Function() alive) act,
  ) async {
    Timer? silence;
    void alive() {
      silence?.cancel();
      silence = Timer(_limits.silence, close);
    }

    alive();
    final all = Timer(
      _limits.answer + _limits.perMegabyte * (bytes / (1 << 20)),
      close,
    );
    try {
      return await Future.any([act(alive), _closed.future]);
    } on FileSystemException {
      rethrow;
    } on PlaceException {
      rethrow;
    } on NetProblem {
      rethrow;
    } catch (error) {
      throw NetProblem(_troubleOf(error));
    } finally {
      silence?.cancel();
      all.cancel();
    }
  }

  static NetTrouble _troubleOf(Object error) => switch (error) {
    NetProblem(:final trouble) => trouble,
    // Without an error of the system the connection just ended.
    TlsException(osError: null) => NetTrouble.offline,
    TlsException() => NetTrouble.untrusted,
    IOException() => NetTrouble.offline,
    _ => NetTrouble.strange,
  };
}
