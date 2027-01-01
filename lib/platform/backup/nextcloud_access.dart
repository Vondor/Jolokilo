// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'backup_place.dart';
import 'key_store.dart';
import 'nextcloud_folder.dart';
import 'nextcloud_sign_in.dart';
import 'phone_browser.dart';

/// The app's sign-in to one Nextcloud: gets it, keeps it in the phone's secret
/// storage, and gives it up again. It knows nothing about backups and needs no
/// database, so it also works while that can't be opened.
///
/// There is one of it while the app runs, because [NextcloudSignIn] remembers
/// things that are nowhere else.
///
///     final problem = await access.signIn('cloud.example.org');
///     if (problem == null) await backups.list(access.place);
///
/// While a backup can be on, ask `BackupJob.signInToNextcloud` instead: it does
/// what has to follow. No method here throws.
final class NextcloudAccess extends ChangeNotifier {
  NextcloudAccess({
    required this._store,
    this._browser = const PhoneBrowser(),
    this._newClient,
    NextcloudSignIn? signIn,
  }) : _signIn = signIn ?? NextcloudSignIn(newClient: _newClient);

  final KeyStore _store;
  final PhoneBrowser _browser;

  /// Only tests have their own.
  final HttpClient Function()? _newClient;
  final NextcloudSignIn _signIn;

  var _kept = const _Kept();

  /// False until [read] has looked into the secret storage.
  bool get isRead => _isRead;
  var _isRead = false;

  /// Something is stored, but the phone does not open it. It may be back later;
  /// if not, signing in again helps.
  bool get isLost => _isLost;
  var _isLost = false;

  /// Whether the server still takes the password shows only when it is asked.
  bool get isSignedIn => _kept.account != null;

  /// A sign-in waits for the user's yes in the browser. It can be true together
  /// with [isSignedIn], if somebody signs in again.
  bool get isWaiting => _kept.pending != null;

  /// What the last sign-in ended with, also if it went on by itself after
  /// Android had ended the app. Null if it worked, or if another one began.
  SignInProblem? get problem => _problem;
  SignInProblem? _problem;

  /// True after [leave] if the server did not say that it took the app's
  /// password back. Then the password may still work, and the user can remove
  /// "Jolokilo" in the security settings of their Nextcloud.
  bool get passwordMayRemain => _passwordMayRemain;
  var _passwordMayRemain = false;

  /// For the screen: `cloud.example.org/nextcloud`, of the sign-in there is or,
  /// without one, of the one that waits.
  String? get server {
    final uri = _kept.account?.server ?? _kept.pending?.server;
    return uri == null
        ? null
        : '${uri.host}${uri.hasPort ? ':${uri.port}' : ''}${uri.path}';
  }

  /// For the screen.
  String? get loginName => _kept.account?.loginName;

  /// Whether the backup is to go there once the user has signed in. It stays
  /// true until [isTurnedOn], also if the app ends in between.
  bool get turnsOn => _kept.turnsOn;

  /// The folder "Jolokilo" there. It can be kept: each step uses the sign-in
  /// there is then, and without one it is [PlaceProblem.gone].
  late final DistantPlace place = _PlaceOfAccess(this);

  /// Looks into the secret storage, once. What can't be opened is tried again
  /// the next time.
  Future<void> read() => _inTurn(() async {
    if (_isRead && !_isLost) return;
    try {
      final stored = await _store.read();
      _kept = stored == null ? const _Kept() : _Kept.of(stored);
      _isLost = false;
    } on KeyStoreProblem {
      _isLost = true;
    } on FormatException {
      _isLost = true;
    }
    _isRead = true;
    notifyListeners();
  });

  /// Asks the server at the address that somebody [typed], opens its page in
  /// the browser, and waits until the user has agreed there, for up to 20
  /// minutes. Null if they are signed in then. What was there before stays until
  /// that moment, and its password is given back then.
  ///
  /// With [SignInProblem.offline] in the end the user may have agreed already:
  /// while [isWaiting], call [goOn] before a new one.
  Future<SignInProblem?> signIn(String typed, {bool turnOn = false}) async {
    final turn = ++_turns;
    bool isOver() => turn != _turns;
    await read();
    await _endPending();
    if (isOver()) return SignInProblem.cancelled;
    _problem = null;
    _passwordMayRemain = false;
    notifyListeners();
    try {
      final pending = await _signIn.start(typed);
      // Before the browser opens: Android can end the app right behind it.
      await _change((it) => isOver() ? it : it.waiting(pending, turnOn));
      if (isOver()) return SignInProblem.cancelled;
      if (!await openPage()) {
        if (isOver()) return SignInProblem.cancelled;
        await cancel();
        return _ends(SignInProblem.noBrowser);
      }
      if (isOver()) return SignInProblem.cancelled;
      return await goOn();
    } on SignInException catch (error) {
      return isOver() ? SignInProblem.cancelled : _ends(error.problem);
    } on KeyStoreProblem {
      return isOver() ? SignInProblem.cancelled : _ends(SignInProblem.notKept);
    }
  }

  SignInProblem _ends(SignInProblem problem) {
    _problem = problem;
    notifyListeners();
    return problem;
  }

  /// Opens the page of the sign-in that waits, also once more. False if nothing
  /// opens it.
  Future<bool> openPage() async => switch (_kept.pending) {
    null => false,
    final pending => await _browser.open(pending.login),
  };

  /// Goes on waiting for the sign-in that began earlier, also before Android
  /// ended the app. If that runs already, the answer is the same.
  Future<SignInProblem?> goOn() {
    final pending = _kept.pending;
    if (pending == null) return Future.value(SignInProblem.cancelled);
    if (_finishing case (:final token, :final end)
        when token == pending.token) {
      return end;
    }
    final end = _finish(pending);
    _finishing = (token: pending.token, end: end);
    return end.whenComplete(() {
      if (_finishing?.end == end) _finishing = null;
    });
  }

  ({String token, Future<SignInProblem?> end})? _finishing;

  Future<SignInProblem?> _finish(PendingSignIn pending) async {
    bool isMine(_Kept it) => it.pending?.token == pending.token;
    _problem = null;
    final NextcloudAccount account;
    try {
      account = await _signIn.finish(pending);
    } on SignInException catch (error) {
      if (!isMine(_kept) || error.problem == SignInProblem.cancelled) {
        return SignInProblem.cancelled;
      }
      if (error.problem != SignInProblem.offline) await _dropPending(pending);
      return _ends(error.problem);
    }
    try {
      var isKept = false;
      await _change((it) {
        isKept = isMine(it);
        return isKept ? it.signedIn(account) : it;
      });
      if (isKept) {
        unawaited(_giveBack());
        return null;
      }
      unawaited(_signIn.signOut(account));
      return SignInProblem.cancelled;
    } on KeyStoreProblem {
      // It would be gone at the next start, and nobody could give it back.
      unawaited(_signIn.signOut(account));
      await _dropPending(pending);
      return _ends(SignInProblem.notKept);
    }
  }

  /// Goes up whenever a sign-in that runs is not wanted any more.
  var _turns = 0;

  /// Ends a sign-in that waits. What was there before stays.
  Future<void> cancel() {
    _turns++;
    return _endPending();
  }

  Future<void> _endPending() async {
    final pending = _kept.pending;
    if (pending == null) return;
    final dropped = _dropPending(pending);
    _signIn.cancel();
    await dropped;
  }

  Future<void> _dropPending(PendingSignIn pending) => _changeAnyway(
    (it) => it.pending?.token == pending.token ? it.withoutPending : it,
  );

  /// The backup goes there now, and that is stored: see [turnsOn].
  Future<void> isTurnedOn() => _changeAnyway((it) => it.turnedOn);

  /// Forgets the sign-in and asks the server to take the app's password back,
  /// [after] what still needs it. What is in the folder stays. If the server
  /// does not do it, [passwordMayRemain] says so.
  Future<void> leave({Future<void>? after}) async {
    await read();
    await cancel();
    if (_isLost) {
      // Nobody can give back what nobody can read.
      _passwordMayRemain = true;
      return _changeAnyway((_) => const _Kept());
    }
    if (_kept.account == null) return;
    // Stored first: if the app ends now, the next start gives it back.
    await _changeAnyway((it) => it.left);
    await after;
    if (!await _giveBack()) {
      _passwordMayRemain = true;
      notifyListeners();
    }
  }

  /// Gives back what an earlier [leave] did not get to, because the app ended.
  Future<void> finishLeaving() async {
    await read();
    if (_kept.leaving.isNotEmpty) await _giveBack();
  }

  /// Once for each: what the server refuses is forgotten all the same (D-064).
  Future<bool> _giveBack() => _giving = _giving.then((_) => _giveBackAll());
  Future<bool> _giving = Future.value(true);

  Future<bool> _giveBackAll() async {
    var isDone = true;
    for (final account in _kept.leaving) {
      if (!await _signIn.signOut(account)) isDone = false;
      await _changeAnyway((it) => it.without(account));
    }
    return isDone;
  }

  Future<NextcloudFolder> _folder() async {
    if (!_isRead || _isLost) await read();
    return switch (_kept.account) {
      null => throw const PlaceException(PlaceProblem.gone, 'not signed in'),
      final account => NextcloudFolder(account, newClient: _newClient),
    };
  }

  /// Stores what [change] makes of it. Throws a [KeyStoreProblem], and then
  /// everything is as before.
  Future<void> _change(_Kept Function(_Kept now) change) => _inTurn(() async {
    final next = change(_kept);
    if (identical(next, _kept) && !_isLost) return;
    if (next.isEmpty) {
      await _store.clear();
    } else {
      await _store.write(next.toBytes());
    }
    _take(next);
  });

  /// The same for what counts in any case: if it can't be stored, it is so at
  /// least until the app ends.
  Future<void> _changeAnyway(_Kept Function(_Kept now) change) async {
    try {
      await _change(change);
    } on KeyStoreProblem {
      _take(change(_kept));
    }
  }

  void _take(_Kept next) {
    _kept = next;
    _isLost = false;
    notifyListeners();
  }

  Future<void> _last = Future.value();

  Future<void> _inTurn(Future<void> Function() action) {
    final mine = _last.then((_) => action());
    _last = mine.then((_) {}, onError: (_) {});
    return mine;
  }
}

/// What lies in the secret storage, as JSON.
final class _Kept {
  const _Kept({
    this.account,
    this.pending,
    this.turnsOn = false,
    this.leaving = const [],
  });

  /// Throws a [FormatException] that says nothing about the content.
  factory _Kept.of(Uint8List bytes) {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      // It would quote it.
      throw const FormatException('No JSON');
    }
    if (json is! Map<String, Object?>) throw const FormatException('No object');
    PendingSignIn? pending;
    try {
      if (json['pending'] case final stored?) {
        pending = PendingSignIn.fromJson(stored);
      }
    } on FormatException {
      // Only this one has to begin anew.
    }
    return _Kept(
      account: switch (json['account']) {
        null => null,
        final stored => NextcloudAccount.fromJson(stored),
      },
      pending: pending,
      turnsOn: json['turns_on'] == true,
      leaving: [
        if (json['leaving'] case final List<Object?> all)
          for (final it in all) NextcloudAccount.fromJson(it),
      ],
    );
  }

  final NextcloudAccount? account;
  final PendingSignIn? pending;
  final bool turnsOn;

  /// Their passwords still have to be taken back on the server.
  final List<NextcloudAccount> leaving;

  bool get isEmpty => account == null && pending == null && leaving.isEmpty;

  _Kept waiting(PendingSignIn pending, bool turnsOn) => _Kept(
    account: account,
    pending: pending,
    turnsOn: turnsOn,
    leaving: leaving,
  );
  _Kept get withoutPending => _Kept(account: account, leaving: leaving);
  _Kept signedIn(NextcloudAccount account) =>
      _Kept(account: account, turnsOn: turnsOn, leaving: left.leaving);
  _Kept get turnedOn => turnsOn && pending == null
      ? _Kept(account: account, leaving: leaving)
      : this;
  _Kept get left => _Kept(leaving: [...leaving, ?account]);
  _Kept without(NextcloudAccount gone) => _Kept(
    account: account,
    pending: pending,
    turnsOn: turnsOn,
    leaving: [
      for (final it in leaving)
        if (it.appPassword != gone.appPassword) it,
    ],
  );

  Uint8List toBytes() => utf8.encode(
    jsonEncode({
      'account': ?account?.toJson(),
      'pending': ?pending?.toJson(),
      if (turnsOn) 'turns_on': true,
      if (leaving.isNotEmpty)
        'leaving': [for (final it in leaving) it.toJson()],
    }),
  );
}

final class _PlaceOfAccess implements DistantPlace {
  const _PlaceOfAccess(this._access);

  final NextcloudAccess _access;

  @override
  Duration longest(int bytes) => NextcloudFolder.longestWith(bytes);
  @override
  Future<List<PlacedFile>> list() async => (await _access._folder()).list();
  @override
  Future<void> write(String name, File from) async =>
      (await _access._folder()).write(name, from);
  @override
  Future<void> read(String name, File to) async =>
      (await _access._folder()).read(name, to);
  @override
  Future<void> delete(String name) async =>
      (await _access._folder()).delete(name);
}
