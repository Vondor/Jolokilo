// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'nextcloud_address.dart';
import 'nextcloud_connection.dart';

enum SignInProblem {
  /// What was typed can't be the address of a server.
  notAnAddress,

  /// The address begins with http://. We never send anything that way.
  notSecure,

  /// The name of the server has letters that the app can't turn into the form
  /// of the internet. It works if that form is typed (`xn--…`).
  otherLetters,

  /// No network, or nobody answers at this address.
  offline,

  /// The server can't prove who it is, for example with a certificate it made
  /// itself, or it does not speak https.
  untrusted,

  /// Somebody answers, but it is no Nextcloud. Perhaps a part of the address
  /// is missing, such as `/nextcloud`, or it has moved.
  noNextcloud,

  /// The Nextcloud names addresses without https or on another server. Whoever
  /// runs it has to change its settings.
  wrongSetUp,

  /// Nobody agreed in the browser within 20 minutes. Starting again helps.
  expired,

  /// This sign-in has already had its answer, and a server gives it only once.
  /// Starting again helps.
  used,

  /// [NextcloudSignIn.cancel] was called.
  cancelled,

  /// No app on the phone opens the page to sign in, see `NextcloudAccess`.
  noBrowser,

  /// The phone could not keep the sign-in in its secret storage, see
  /// `NextcloudAccess`. Starting again can help.
  notKept,

  /// Anything else. Starting again can help.
  failed,
}

final class SignInException implements Exception {
  const SignInException(this.problem, [this.detail]);

  final SignInProblem problem;

  /// For the log, never for the screen. It names no server and no person.
  final String? detail;

  @override
  String toString() => 'SignInException: ${problem.name} ${detail ?? ''}';
}

/// What the app needs to use somebody's Nextcloud. [appPassword] is made for
/// this app alone and opens all their files there, so it belongs into the
/// phone's secret storage and nowhere else.
final class NextcloudAccount {
  const NextcloudAccount({
    required this.server,
    required this.loginName,
    required this.userId,
    required this.appPassword,
  });

  /// Throws a [FormatException] that says nothing about the content.
  factory NextcloudAccount.fromJson(Object? json) {
    if (json
        case {
          'server': final String server,
          'login_name': final String loginName,
          'user_id': final String userId,
          'app_password': final String appPassword,
        }
        when _isUserId(userId) &&
            _isPlain(loginName) &&
            _isPlain(appPassword)) {
      try {
        return NextcloudAccount(
          server: nextcloudAddress(server),
          loginName: loginName,
          userId: userId,
          appPassword: appPassword,
        );
      } on AddressException {
        // Below.
      }
    }
    throw const FormatException('No Nextcloud account');
  }

  /// Begins with https:// and has no slash at the end.
  final Uri server;
  final String loginName;

  /// The name of their folder on the server. It can differ from [loginName],
  /// for example if somebody signs in with their email address.
  final String userId;
  final String appPassword;

  /// For the secret storage.
  Map<String, String> toJson() => {
    'server': '$server',
    'login_name': loginName,
    'user_id': userId,
    'app_password': appPassword,
  };

  @override
  String toString() => 'NextcloudAccount';
}

/// A sign-in that waits for the user's yes in the browser. It is a plain value
/// without anything running: as long as somebody keeps it, [NextcloudSignIn]
/// can go on with it. [token] is secret.
final class PendingSignIn {
  const PendingSignIn({
    required this.server,
    required this.login,
    required this.poll,
    required this.token,
    required this.started,
    this.answer,
  });

  final Uri server;

  /// The page to open in the browser.
  final Uri login;

  /// Where to ask whether the user agreed.
  final Uri poll;
  final String token;
  final DateTime started;

  /// The user has agreed. Only the name of their folder is still missing, and
  /// the server does not give this a second time, see
  /// [NextcloudSignIn.onReceived].
  final ReceivedPassword? answer;

  PendingSignIn answered(ReceivedPassword answer) => PendingSignIn(
    server: server,
    login: login,
    poll: poll,
    token: token,
    started: started,
    answer: answer,
  );

  /// Throws a [FormatException] that says nothing about the content.
  factory PendingSignIn.fromJson(Object? json) {
    if (json
        case {
          'server': final String server,
          'login': final String login,
          'poll': final String poll,
          'token': final String token,
          'started_utc_ms': final int started,
        }
        when _isPlain(token) && started.abs() < 1 << 48) {
      try {
        final at = nextcloudAddress(server);
        final loginAt = Uri.parse(login);
        final pollAt = Uri.parse(poll);
        if (isSameServer(loginAt, at) && isSameServer(pollAt, at)) {
          return PendingSignIn(
            server: at,
            login: loginAt,
            poll: pollAt,
            token: token,
            started: DateTime.fromMillisecondsSinceEpoch(started, isUtc: true),
            answer: switch (json['answer']) {
              {
                'server': final String server,
                'login_name': final String loginName,
                'app_password': final String appPassword,
              }
                  when _isPlain(loginName) && _isPlain(appPassword) =>
                (
                  server: nextcloudAddress(server),
                  loginName: loginName,
                  appPassword: appPassword,
                ),
              _ => null,
            },
          );
        }
      } on AddressException {
        // Below.
      } on FormatException {
        // It would name the address.
      }
    }
    throw const FormatException('No sign-in');
  }

  /// The server forgets it after this time.
  static const validFor = Duration(minutes: 20);

  /// For the secret storage.
  Map<String, Object> toJson() => {
    'server': '$server',
    'login': '$login',
    'poll': '$poll',
    'token': token,
    'started_utc_ms': started.millisecondsSinceEpoch,
    if (answer case final answer?)
      'answer': {
        'server': '${answer.server}',
        'login_name': answer.loginName,
        'app_password': answer.appPassword,
      },
  };

  @override
  String toString() => 'PendingSignIn';
}

/// What the server gives once the user has agreed.
typedef ReceivedPassword = ({Uri server, String loginName, String appPassword});

/// [isKept]: somebody else gives it back, see [NextcloudSignIn.onReceived].
typedef _Received = ({
  PendingSignIn pending,
  ReceivedPassword answer,
  bool isKept,
});

/// Signs the app in to somebody's own Nextcloud, with Nextcloud's "Login flow
/// v2": the user signs in in their browser, the app never sees their password
/// and gets one of its own, which they can take back on the server.
///
/// [start], then open [PendingSignIn.login] in the browser, then [finish].
final class NextcloudSignIn {
  NextcloudSignIn({
    this._newClient,
    this._limits = const NetLimits(
      silence: Duration(seconds: 20),
      answer: Duration(seconds: 30),
    ),
    this._askEvery = const Duration(seconds: 2),
    this._tryUserFor = const Duration(minutes: 2),
    this._now = DateTime.now,
  });

  /// Only tests have their own.
  final HttpClient Function()? _newClient;
  final NetLimits _limits;
  final Duration _askEvery;
  final Duration _tryUserFor;
  final DateTime Function() _now;

  _Waiting? _waiting;

  /// The tokens whose answer came, for which the server has no second one.
  final _used = <String>{};

  /// How long the sign-ins started here have been waiting. The phone's clock
  /// may jump.
  final _since = <String, Stopwatch>{};

  /// The server gives the password away only once, so it is kept here until
  /// [finish] has everything.
  _Received? _received;

  /// Asks the server at the address that somebody [typed] for a new sign-in.
  /// Nothing about the user is sent. Throws a [SignInException].
  Future<PendingSignIn> start(String typed) async {
    final List<Uri> servers;
    try {
      servers = nextcloudAddresses(typed);
    } on AddressException catch (error) {
      throw SignInException(switch (error.problem) {
        AddressProblem.notAnAddress => SignInProblem.notAnAddress,
        AddressProblem.notSecure => SignInProblem.notSecure,
        AddressProblem.otherLetters => SignInProblem.otherLetters,
      });
    }
    SignInException? problem;
    for (final server in servers) {
      try {
        return await _start(server);
      } on SignInException catch (error) {
        // A shorter address can only help if somebody else answered.
        if (error.problem != SignInProblem.noNextcloud &&
            error.problem != SignInProblem.failed) {
          rethrow;
        }
        // "failed" comes from a server in trouble and says more.
        if (problem?.problem != SignInProblem.failed) problem = error;
      }
    }
    throw problem!;
  }

  Future<PendingSignIn> _start(Uri server) async {
    final started = _now();
    final waiting = Stopwatch()..start();
    final connection = _connect(server);
    try {
      final answer = await connection.ask(
        'POST',
        addressOf(server, ['index.php', 'login', 'v2']),
      );
      if (answer.status != HttpStatus.ok) {
        throw SignInException(
          answer.status >= 500 || answer.status == HttpStatus.tooManyRequests
              ? SignInProblem.failed
              : SignInProblem.noNextcloud,
          'start ${answer.status}',
        );
      }
      if (_json(answer.body)
          case {
            'poll': {
              'token': final String token,
              'endpoint': final String poll,
            },
            'login': final String login,
          }
          when _isPlain(token)) {
        final pollAt = Uri.tryParse(poll);
        final loginAt = Uri.tryParse(login);
        if (pollAt == null ||
            loginAt == null ||
            !isSameServer(pollAt, server) ||
            !isSameServer(loginAt, server)) {
          throw const SignInException(SignInProblem.wrongSetUp, 'start');
        }
        _since[token] = waiting;
        return PendingSignIn(
          server: server,
          login: loginAt,
          poll: pollAt,
          token: token,
          started: started,
        );
      }
      throw const SignInException(SignInProblem.noNextcloud, 'start');
    } on NetProblem catch (error) {
      throw SignInException(switch (error.trouble) {
        NetTrouble.offline => SignInProblem.offline,
        NetTrouble.untrusted => SignInProblem.untrusted,
        NetTrouble.moved || NetTrouble.strange => SignInProblem.noNextcloud,
      }, 'start: ${error.trouble.name}');
    } finally {
      connection.close();
    }
  }

  /// Waits until the user has agreed in the browser. A lost network does not
  /// end it. Throws a [SignInException].
  ///
  /// It can be called again with the same [pending], also after
  /// [SignInProblem.offline], after [cancel], or by a new [NextcloudSignIn] if
  /// Android had ended the app. If it still runs, the answer is the same; with
  /// another [pending] the one before is cancelled. Once the answer came, it
  /// ends with [SignInProblem.used]; only the same [NextcloudSignIn] knows that,
  /// another one asks until the time is over. With [PendingSignIn.answer] it
  /// does not ask for that again.
  Future<NextcloudAccount> finish(PendingSignIn pending) {
    if (_waiting case final before?) {
      if (before.pending.token == pending.token) return before.account;
      cancel();
    }
    if (_received?.pending.token != pending.token) cancel();
    if (pending.answer case final answer?) {
      _received ??= (pending: pending, answer: answer, isKept: true);
    }
    if (_received == null && _used.contains(pending.token)) {
      return Future.error(const SignInException(SignInProblem.used));
    }
    final waiting = _Waiting(pending);
    _waiting = waiting;
    waiting.account = _finish(waiting).whenComplete(() {
      waiting.end();
      if (identical(_waiting, waiting)) _waiting = null;
    });
    return waiting.account;
  }

  /// Ends [finish]. If the server had already given the app a password, it is
  /// told to forget it, unless [onReceived] took care of it.
  ///
  /// If that answer is on its way just then, or the network is gone, the
  /// password stays valid on the server though nobody has it any more. The
  /// user can remove "Jolokilo" in the security settings of their Nextcloud.
  /// [onLeftBehind] hears of it in the second case.
  void cancel() {
    _waiting?.end();
    _waiting = null;
    if (_received case final received?) {
      _received = null;
      unawaited(_forget(received));
    }
  }

  /// Hears the address of a server that gave the app a password which nobody
  /// keeps and which could not be given back. Not about [signOut], which says
  /// it itself.
  void Function(Uri server)? onLeftBehind;

  /// Gets the sign-in with its [PendingSignIn.answer] as soon as the password
  /// is there, to store it before anything else can go wrong. True if it is
  /// stored: then whoever stored it gives the password back if the sign-in does
  /// not come to its end. Must not throw.
  Future<bool> Function(PendingSignIn answered)? onReceived;

  /// Takes the app's password for [account] back on the server. It returns
  /// whether the password is known to work no more, also if somebody had taken
  /// it back before, and never throws: the app forgets the account in any case.
  /// If it is false, the password may still work, and the user can look for
  /// "Jolokilo" in the security settings of their Nextcloud.
  Future<bool> signOut(NextcloudAccount account) =>
      _withdraw(account.server, account.loginName, account.appPassword);

  Future<NextcloudAccount> _finish(_Waiting waiting) async {
    var received = _received;
    if (received == null) {
      final answer = await _ask(waiting);
      final pending = waiting.pending.answered(answer);
      received = (
        pending: pending,
        answer: answer,
        isKept: await onReceived?.call(pending) ?? false,
      );
      if (waiting.isOver) {
        unawaited(_forget(received));
        throw const SignInException(SignInProblem.cancelled);
      }
      _received = received;
    }
    final (:server, :loginName, :appPassword) = received.answer;
    final String userId;
    try {
      userId = await _userId(waiting, received.answer);
    } on SignInException catch (error) {
      if (error.problem != SignInProblem.offline &&
          identical(_received, received)) {
        _received = null;
        await _forget(received);
      }
      rethrow;
    }
    _received = null;
    return NextcloudAccount(
      server: server,
      loginName: loginName,
      userId: userId,
      appPassword: appPassword,
    );
  }

  Future<ReceivedPassword> _ask(_Waiting waiting) async {
    final pending = waiting.pending;
    final running = Stopwatch()..start();
    while (true) {
      final received = await _once(waiting, pending.server, null, null, (
        connection,
      ) async {
        final answer = await connection.ask(
          'POST',
          pending.poll,
          headers: const {
            HttpHeaders.contentTypeHeader: 'application/x-www-form-urlencoded',
          },
          body: utf8.encode('token=${Uri.encodeQueryComponent(pending.token)}'),
        );
        // 404 is "not yet". Any other answer can be a server that restarts.
        return answer.status == HttpStatus.ok
            ? _readReceived(pending, answer.body)
            : null;
      });
      if (received != null) return received;
      // Only after asking: the user may have agreed in time while Android held
      // the app. The phone's clock counts only for a sign-in from before the
      // app was ended.
      final waited =
          _since[pending.token]?.elapsed ?? _now().difference(pending.started);
      if (waited > PendingSignIn.validFor ||
          running.elapsed > PendingSignIn.validFor) {
        throw const SignInException(SignInProblem.expired);
      }
      await waiting.pause(_askEvery);
    }
  }

  /// Null if it is worth asking again.
  Future<R?> _once<R extends Object>(
    _Waiting waiting,
    Uri server,
    String? loginName,
    String? password,
    Future<R?> Function(NextcloudConnection connection) ask,
  ) async {
    if (waiting.isOver) throw const SignInException(SignInProblem.cancelled);
    final connection = _connect(server, loginName, password);
    waiting.connection = connection;
    try {
      return await ask(connection);
    } on NetProblem catch (error) {
      // The password was in there, and it does not come twice.
      final isLost = error.status == HttpStatus.ok && password == null;
      if (isLost) {
        _used.add(waiting.pending.token);
        onLeftBehind?.call(server);
      }
      if (waiting.isOver) {
        throw const SignInException(SignInProblem.cancelled);
      }
      if (isLost) {
        throw SignInException(
          SignInProblem.failed,
          'answer lost: ${error.trouble.name}',
        );
      }
      // It would say the same the next time. Only a server in trouble, and one
      // that has no password for us yet, can have another answer later.
      final isFinal = switch (error.trouble) {
        NetTrouble.moved => true,
        NetTrouble.strange => password != null && (error.status ?? 0) < 500,
        NetTrouble.offline || NetTrouble.untrusted => false,
      };
      if (isFinal) {
        throw SignInException(SignInProblem.failed, error.trouble.name);
      }
      return null;
    } finally {
      waiting.connection = null;
      connection.close();
    }
  }

  ReceivedPassword _readReceived(PendingSignIn pending, List<int> body) {
    _used.add(pending.token);
    if (_json(body)
        case {
          'server': final String server,
          'loginName': final String loginName,
          'appPassword': final String appPassword,
        }
        when _isPlain(loginName) && _isPlain(appPassword)) {
      Uri? at;
      try {
        at = nextcloudAddress(server);
      } on AddressException {
        // Below.
      }
      final received = (
        server: at ?? pending.server,
        loginName: loginName,
        appPassword: appPassword,
      );
      if (at == null || !isSameServer(at, pending.server)) {
        unawaited(
          _withdrawOrSay((
            server: pending.server,
            loginName: loginName,
            appPassword: appPassword,
          )),
        );
        throw const SignInException(SignInProblem.wrongSetUp, 'answer');
      }
      return received;
    }
    // A password may have been in there.
    onLeftBehind?.call(pending.server);
    throw const SignInException(SignInProblem.failed, 'answer');
  }

  /// Asks for the name of the user's folder (see [NextcloudAccount.userId]).
  Future<String> _userId(_Waiting waiting, ReceivedPassword received) async {
    final running = Stopwatch()..start();
    while (true) {
      final userId = await _once(
        waiting,
        received.server,
        received.loginName,
        received.appPassword,
        (connection) async {
          final answer = await connection.ask(
            'GET',
            addressOf(received.server, ['ocs', 'v1.php', 'cloud', 'user']),
            headers: _ocs,
          );
          if (answer.status >= 500 ||
              answer.status == HttpStatus.tooManyRequests) {
            return null;
          }
          if (answer.status == HttpStatus.ok) {
            if (_json(answer.body)
                case {'ocs': {'data': {'id': final String id}}}
                when _isUserId(id)) {
              return id;
            }
          }
          throw SignInException(SignInProblem.failed, 'user ${answer.status}');
        },
      );
      if (userId != null) return userId;
      if (running.elapsed > _tryUserFor) {
        throw const SignInException(SignInProblem.offline, 'user');
      }
      await waiting.pause(_askEvery);
    }
  }

  Future<void> _forget(_Received received) async {
    if (!received.isKept) await _withdrawOrSay(received.answer);
  }

  Future<void> _withdrawOrSay(ReceivedPassword received) async {
    final (:server, :loginName, :appPassword) = received;
    if (!await _withdraw(server, loginName, appPassword)) {
      onLeftBehind?.call(server);
    }
  }

  Future<bool> _withdraw(Uri server, String loginName, String password) async {
    final connection = _connect(server, loginName, password);
    try {
      final answer = await connection.ask(
        'DELETE',
        addressOf(server, ['ocs', 'v2.php', 'core', 'apppassword']),
        headers: _ocs,
      );
      // The server does not know the password any more, for example because the
      // user has revoked it there.
      if (answer.status == HttpStatus.unauthorized) return true;
      if (answer.status != HttpStatus.ok) return false;
      return switch (_json(answer.body)) {
        {'ocs': {'meta': {'statuscode': 100 || 200}}} => true,
        _ => false,
      };
    } on NetProblem {
      return false;
    } finally {
      connection.close();
    }
  }

  NextcloudConnection _connect(
    Uri server, [
    String? loginName,
    String? password,
  ]) => NextcloudConnection(
    server,
    loginName: loginName,
    password: password,
    newClient: _newClient,
    limits: _limits,
  );

  static const _ocs = {
    'OCS-APIRequest': 'true',
    HttpHeaders.acceptHeader: 'application/json',
  };
}

/// One run of [NextcloudSignIn.finish].
final class _Waiting {
  _Waiting(this.pending);

  final PendingSignIn pending;
  late final Future<NextcloudAccount> account;
  NextcloudConnection? connection;
  Timer? _timer;
  Completer<void>? _pause;

  var isOver = false;

  void end() {
    isOver = true;
    connection?.close();
    _timer?.cancel();
    if (_pause case final pause? when !pause.isCompleted) pause.complete();
  }

  Future<void> pause(Duration time) {
    if (isOver) return Future.value();
    final pause = _pause = Completer<void>();
    _timer = Timer(time, () {
      if (!pause.isCompleted) pause.complete();
    });
    return pause.future;
  }
}

Object? _json(List<int> body) {
  try {
    return jsonDecode(utf8.decode(body));
  } on FormatException {
    return null;
  }
}

/// Something a person or server can have given as a name or password.
bool _isPlain(String text) =>
    text.isNotEmpty &&
    text.length <= 4096 &&
    !text.contains(RegExp(r'[\x00-\x1f\x7f]'));

/// It becomes a part of an address, so it must be one folder and no more.
bool _isUserId(String text) =>
    _isPlain(text) &&
    text != '.' &&
    text != '..' &&
    !text.contains(RegExp(r'[/\\]'));
