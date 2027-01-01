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
    this.perMegabyte = const Duration(seconds: 40),
  });

  /// Without a single byte moving, as far as the app can see. While it sends a
  /// file it only sees the system taking the bytes, which can be long before
  /// they leave the phone, so then [perMegabyte] comes on top of it.
  final Duration silence;

  /// For a whole question and its answer, without the file in it.
  final Duration answer;

  /// For the file, on top of [answer]. 40 seconds are 26 KB in a second.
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
      // Otherwise a small answer could become a huge one; see _Collector.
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
  }) => _limited(bytes, (clock) async {
    final response = await _send(method, uri, headers, (request) async {
      if (file == null) {
        request
          ..contentLength = body.length
          ..add(body);
      } else {
        request.contentLength = bytes;
        await request.addStream(
          file.openRead(0, bytes).map((part) {
            clock.sees(bytes);
            return part;
          }),
        );
      }
    });
    clock.sees();
    final status = response.statusCode;
    try {
      if (response.contentLength > most) {
        throw const NetProblem(NetTrouble.strange);
      }
      final answer = _Collector(most);
      final unpack = _isPacked(response)
          ? gzip.decoder.startChunkedConversion(answer)
          : answer;
      await for (final part in response) {
        clock.sees();
        unpack.add(part);
      }
      unpack.close();
      return (
        status: status,
        body: answer.bytes.takeBytes(),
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
  }) => _limited(0, (clock) async {
    final response = await _send('GET', uri, const {}, (_) async {});
    final status = response.statusCode;
    if (status != HttpStatus.ok) return status;
    // A file says itself how long it is, and no packed one does.
    if (_isPacked(response)) throw NetProblem(NetTrouble.strange, status);
    final expected = response.contentLength >= 0
        ? response.contentLength
        : await size();
    if (expected > most) throw const NetProblem(NetTrouble.strange);
    clock
      ..expects(expected)
      ..sees();
    final file = await to.open(mode: FileMode.writeOnly);
    try {
      var received = 0;
      await for (final part in response) {
        clock.sees();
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
    // Without this Dart asks for gzip, whatever autoUncompress says.
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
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
    return response;
  }

  /// Something between the server and us may pack an answer though we did not
  /// ask for it. That must not lose the one answer with the password.
  static bool _isPacked(HttpClientResponse response) {
    final how = response.headers[HttpHeaders.contentEncodingHeader];
    return switch (how?.join(',').trim().toLowerCase()) {
      null || '' || 'identity' => false,
      'gzip' || 'x-gzip' => true,
      _ => throw NetProblem(NetTrouble.strange, response.statusCode),
    };
  }

  /// Runs [act], which tells the clock whenever something moved. Nothing but a
  /// [NetProblem], a [FileSystemException] or what `size` of [download] throws
  /// as a [PlaceException] comes out.
  Future<R> _limited<R>(int bytes, Future<R> Function(_Clock clock) act) async {
    final clock = _Clock(_limits, close)
      ..expects(bytes)
      ..sees(bytes);
    try {
      return await Future.any([act(clock), _closed.future]);
    } on FileSystemException {
      rethrow;
    } on PlaceException {
      rethrow;
    } on NetProblem {
      rethrow;
    } catch (error) {
      throw NetProblem(_troubleOf(error));
    } finally {
      clock.stop();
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

/// Calls [_giveUp] when something takes too long.
final class _Clock {
  _Clock(this._limits, this._giveUp);

  final NetLimits _limits;
  final void Function() _giveUp;
  Timer? _silence;
  Timer? _all;

  Duration _for(int bytes) => _limits.perMegabyte * (bytes / (1 << 20));

  /// A file of so many [bytes] goes over the line from now on.
  void expects(int bytes) {
    _all?.cancel();
    _all = Timer(_limits.answer + _for(bytes), _giveUp);
  }

  /// Something moved. Up to [unsent] bytes may still be in the phone.
  void sees([int unsent = 0]) {
    _silence?.cancel();
    _silence = Timer(_limits.silence + _for(unsent), _giveUp);
  }

  void stop() {
    _silence?.cancel();
    _all?.cancel();
  }
}

/// Takes at most [_most] bytes. What unpacks an answer hands them over in small
/// parts, so a few bytes that would become gigabytes end here at once.
final class _Collector implements Sink<List<int>> {
  _Collector(this._most);

  final int _most;
  final bytes = BytesBuilder(copy: false);

  @override
  void add(List<int> part) {
    if (bytes.length + part.length > _most) {
      throw const NetProblem(NetTrouble.strange);
    }
    bytes.add(part);
  }

  @override
  void close() {}
}
