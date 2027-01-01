// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'backup_place.dart';
import 'key_store.dart';
import 'nextcloud_folder.dart';
import 'nextcloud_path.dart';
import 'nextcloud_search.dart';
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
/// It can hold two sign-ins at once. One is that of the backup. The other is a
/// visit: somebody signed in only to get a backup back, and if that is at
/// another server, the backup does not notice, see [isVisiting].
///
/// While a backup can be on, ask `BackupJob.signInToNextcloud` instead: it does
/// what has to follow. No method here throws.
final class NextcloudAccess extends ChangeNotifier {
  NextcloudAccess({
    required this._store,
    this._browser = const PhoneBrowser(),
    this._newClient,
    NextcloudSignIn? signIn,
  }) : _signIn = signIn ?? NextcloudSignIn(newClient: _newClient) {
    _signIn
      ..onLeftBehind = ((server) =>
          unawaited(_changeAnyway((it) => it.leftBehindAt(_textOf(server)!))))
      ..onReceived = _keepAnswer;
  }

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
  /// Also true if it is only a visit.
  bool get isSignedIn => _kept.account != null || isVisiting;

  /// Signed in only to get a backup back. The backup goes there only if
  /// [takeOver] says so.
  bool get isVisiting => _kept.visit != null;

  /// A sign-in waits for the user's yes in the browser. It can be true together
  /// with [isSignedIn], if somebody signs in again.
  bool get isWaiting => _kept.pending != null;

  /// What the last sign-in ended with, also if it went on by itself after
  /// Android had ended the app. Null if it worked, or if another one began.
  SignInProblem? get problem => _problem;
  SignInProblem? _problem;

  /// The servers that did not say that they took the app's password back. It
  /// may still work there, and the user can remove "Jolokilo" in the security
  /// settings of that Nextcloud. As [server] says it, or empty if nobody knows
  /// any more which one it was. It is stored until [dismissRemains].
  ///
  /// One of them can be in use again, with a newer password: then the user must
  /// not remove that one.
  List<String> get remains => _kept.remains;

  /// Whether there are any [remains].
  bool get passwordMayRemain => remains.isNotEmpty;

  /// The user has read about this [server], one of [remains].
  Future<void> dismissRemains(String server) =>
      _changeAnyway((it) => it.dismissed(server));

  /// For the screen: `cloud.example.org/nextcloud`, where the backup has its
  /// sign-in. Null without one, also during a visit: whoever is asked to sign in
  /// again there must not be sent to another server.
  String? get server => _textOf(_kept.account?.account.server);

  /// For the screen, of the same.
  String? get loginName => _kept.account?.account.loginName;

  /// The folder of the backup there, such as `Backups/Jolokilo`. Null without a
  /// sign-in.
  String? get folder => _kept.account?.path;

  /// For the screen: where [place] is.
  String? get placeServer => _textOf(_newest?.account.server);
  String? get placeFolder => _newest?.path;

  /// Where the backup goes if it goes to the Nextcloud of [place]. The folder
  /// where a backup was found can have any name; see [ownFolderIn].
  String? get placeFolderForBackup => switch (_newest) {
    null => null,
    final seat => ownFolderIn(seat.path),
  };

  /// Whether the folder of [place] was ever seen there. If not, nobody knows
  /// yet where the backups are, see [findFolders].
  bool get knowsPlaceFolder => _newest?.isKnown ?? false;

  static String? _textOf(Uri? uri) => uri == null
      ? null
      : '${uri.host}${uri.hasPort ? ':${uri.port}' : ''}${uri.path}';

  _Seat? get _newest => _kept.visit ?? _kept.account;

  /// Whether the backup is to go to where the sign-in that waits leads.
  bool get turnsOn => _kept.pending != null && _kept.pendingTurnsOn;

  /// The user has signed in for the backup to go there, and that did not happen
  /// yet. It stays true until [isTurnedOn], also if the app ends in between.
  bool get wantsBackup =>
      (_kept.visit?.turnsOn ?? false) || (_kept.account?.turnsOn ?? false);

  /// The folder of the newest sign-in, to look at what is there and to get it
  /// back. It can be kept: each step uses the sign-in there is then,
  /// and without one it is [PlaceProblem.gone].
  late final DistantPlace place = _PlaceOfAccess(this, () => _newest);

  /// The same of the sign-in of the backup. To make one, see [useForBackup].
  late final DistantPlace backupPlace = _PlaceOfAccess(
    this,
    () => _kept.account,
  );

  /// Runs [act] with the folder of the sign-in that the backup has now. It
  /// stays this one until [act] ends, whatever the user does meanwhile, and its
  /// password is not given back before. Without one the folder is
  /// [PlaceProblem.gone].
  Future<R> useForBackup<R>(Future<R> Function(DistantPlace place) act) async {
    if (!_isRead || _isLost) await read();
    final seat = _kept.account;
    if (seat == null) return act(const _Nowhere());
    final end = Completer<void>();
    final use = (account: seat.account, end: end.future);
    _uses.add(use);
    try {
      return await act(_folderOf(seat));
    } finally {
      _uses.remove(use);
      end.complete();
    }
  }

  /// By the sign-in, not by the folder: one sign-in can have two of them.
  final _uses = <({NextcloudAccount account, Future<void> end})>{};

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
  /// minutes. Null if they are signed in then.
  ///
  /// It is a visit then, see [isVisiting], also with [turnOn]: until [takeOver]
  /// the backup keeps the sign-in it has. Only if that is for the same user of
  /// the same server, the new one takes its place at once. What nobody needs
  /// any more is given back.
  ///
  /// With [SignInProblem.offline] in the end the user may have agreed already:
  /// while [isWaiting], call [goOn] before a new one.
  ///
  /// [folder] is where the backup goes there, see [nextcloudPath], or what
  /// [place] shows. It belongs to this sign-in from the beginning, also if the
  /// app ends behind the browser.
  ///
  /// [onKept] runs when it is stored, and with it everything that was [leave]d
  /// before, and before the browser opens.
  Future<SignInProblem?> signIn(
    String typed, {
    String folder = nextcloudFolderName,
    bool turnOn = false,
    Future<void> Function()? onKept,
  }) async {
    final turn = ++_turns;
    bool isOver() => turn != _turns;
    await read();
    await _endPending();
    if (isOver()) return SignInProblem.cancelled;
    _problem = null;
    notifyListeners();
    try {
      final path = await _composed(folder);
      final pending = await _signIn.start(typed);
      // Before the browser opens: Android can end the app right behind it.
      await _change((it) => isOver() ? it : it.waiting(pending, path, turnOn));
      if (isOver()) return SignInProblem.cancelled;
      await onKept?.call();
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

  /// Nextcloud keeps names in this form, and finds them in it. Without it "ü"
  /// from another keyboard would look like another folder here.
  Future<String> _composed(String path) async {
    try {
      final composed = await _store.composed(path);
      return isNextcloudPath(composed) ? composed : path;
    } on KeyStoreProblem {
      return path;
    }
  }

  /// The backup goes to another [folder] in the same Nextcloud from now on,
  /// with the sign-in it has: [wantsBackup] is true until [isTurnedOn]. It is a
  /// place of its own, see [DistantPlace.mark], and is made when the first
  /// backup goes there. Nothing in the old one is touched. Throws a
  /// [KeyStoreProblem] if the phone can't store it; then nothing changes.
  Future<void> moveTo(String folder) async {
    await read();
    final path = await _composed(folder);
    await _change((it) => it.movedTo(path));
  }

  /// [place] shows another [folder] of the same Nextcloud, to get a backup back
  /// from there. The backup does not move. One that [isTyped] is for
  /// [nextcloudPath] to make; any other is as [findFolders] named it.
  Future<void> lookInto(String folder, {bool isTyped = false}) async {
    await read();
    final path = isTyped ? await _composed(folder) : folder;
    await _changeAnyway((it) => it.lookingInto(path));
  }

  /// The folders with backups in the Nextcloud of [place], see
  /// [findNextcloudFolders].
  Future<List<FoundFolder>> findFolders() async {
    if (!_isRead || _isLost) await read();
    final seat = _newest;
    if (seat == null) throw _gone;
    try {
      final found = await findNextcloudFolders(
        seat.account,
        newClient: _newClient,
      );
      _notSearchable = null;
      return found;
    } on PlaceException catch (error) {
      // Without a network that says nothing about the server.
      if (error.problem != PlaceProblem.offline) _notSearchable = seat.account;
      rethrow;
    }
  }

  NextcloudAccount? _notSearchable;

  /// Whether the last [findFolders] with the sign-in of [place] failed. Known
  /// only until the app ends.
  bool get hasSearchFailed => switch ((_notSearchable, _newest)) {
    (final account?, final seat?) => seat.sharesPasswordWith(account),
    _ => false,
  };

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
      unawaited(_signOut(account));
      return SignInProblem.cancelled;
    } on KeyStoreProblem {
      // It would be gone at the next start, and nobody could give it back.
      // With an answer, [_dropPending] does that.
      if (_kept.pending?.answer == null) unawaited(_signOut(account));
      await _dropPending(pending);
      return _ends(SignInProblem.notKept);
    }
  }

  /// The server gives the password only once, and the app can end, or lose the
  /// network for longer, before the sign-in is complete.
  Future<bool> _keepAnswer(PendingSignIn answered) async {
    var isKept = false;
    try {
      await _change((it) {
        isKept = it.pending?.token == answered.token;
        return isKept ? it.answered(answered) : it;
      });
      return isKept;
    } on KeyStoreProblem {
      return false;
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

  Future<void> _dropPending(PendingSignIn pending) async {
    await _changeAnyway(
      (it) => it.pending?.token == pending.token ? it.withoutPending : it,
    );
    unawaited(finishLeaving());
  }

  /// The backup goes to where the user signed in for it. If they did that only
  /// for a visit, this happens only if the backup has no sign-in of its own.
  /// [wantsBackup] is true from then on, until [isTurnedOn]. Whoever calls it
  /// gives back the old one with [finishLeaving].
  Future<void> takeOver() => _changeAnyway((it) => it.takenOver);

  /// The backup goes there now, and that is stored: see [wantsBackup].
  Future<void> isTurnedOn() => _changeAnyway((it) => it.turnedOn);

  /// Forgets every sign-in and asks the servers to take the app's passwords
  /// back, once no backup needs them any more, see [useForBackup]. What is in
  /// the folders stays. If a server does not do it, [remains] says so.
  ///
  /// The sign-in is forgotten at once, but without a network or with a backup on
  /// its way the rest takes minutes: no page should wait for this.
  /// [onForgotten] runs when it is stored that they have to be given back: from
  /// then on the next start does it if the app ends.
  Future<void> leave({Future<void> Function()? onForgotten}) async {
    await read();
    await cancel();
    // Nobody can give back what nobody can read: then `_take` says so.
    if (await _changeAnyway((it) => it.left, evenIfLost: true)) {
      await onForgotten?.call();
    }
    await finishLeaving();
  }

  /// The same only for a visit. Not if the backup is about to go there.
  Future<void> endVisit() async {
    await read();
    await _changeAnyway((it) => it.withoutVisit);
    await finishLeaving();
  }

  /// Gives back what is not needed any more, also what was left over because
  /// the app ended.
  Future<void> finishLeaving() async {
    await read();
    if (_kept.leaving.isNotEmpty) await _giveBack();
  }

  /// Once for each: what the server refuses is forgotten all the same (D-064).
  Future<void> _giveBack() => _giving = _giving.then((_) => _giveBackAll());
  Future<void> _giving = Future.value();

  Future<void> _giveBackAll() async {
    for (final seat in _kept.leaving) {
      await Future.wait([
        for (final use in _uses)
          if (seat.sharesPasswordWith(use.account)) use.end,
      ]);
      final isGone = await _signIn.signOut(seat.account);
      // In one step: one of the two is always stored.
      await _changeAnyway(
        (it) => isGone
            ? it.without(seat)
            : it.without(seat).leftBehindAt(_textOf(seat.account.server)!),
      );
    }
  }

  Future<void> _signOut(NextcloudAccount account) async {
    if (await _signIn.signOut(account)) return;
    await _changeAnyway((it) => it.leftBehindAt(_textOf(account.server)!));
  }

  NextcloudFolder _folderOf(_Seat seat) => NextcloudFolder(
    seat.account,
    path: seat.path,
    isKnown: seat.isKnown,
    onKnown: (path) async {
      await _changeAnyway((it) => it.knowing(seat.mark, path));
    },
    mark: seat.mark,
    newClient: _newClient,
  );

  Future<NextcloudFolder> _folder(_Seat? Function() which) async {
    if (!_isRead || _isLost) await read();
    return switch (which()) {
      null => throw _gone,
      final seat => _folderOf(seat),
    };
  }

  static const _gone = PlaceException(PlaceProblem.gone, 'not signed in');

  /// Stores what [change] makes of it. Throws a [KeyStoreProblem], and then
  /// everything is as before.
  Future<void> _change(
    _Kept Function(_Kept now) change, {
    bool evenIfLost = false,
  }) => _inTurn(() async {
    final changed = change(_kept);
    if (identical(changed, _kept) && !_isBehind && !(_isLost && evenIfLost)) {
      return;
    }
    final next = _withWhatIsLost(changed);
    if (next.isEmpty) {
      await _store.clear();
    } else {
      await _store.write(next.toBytes());
    }
    _isBehind = false;
    _take(next);
  });

  /// The same for what counts in any case: if it can't be stored, it is so at
  /// least until the app ends. False then.
  Future<bool> _changeAnyway(
    _Kept Function(_Kept now) change, {
    bool evenIfLost = false,
  }) async {
    try {
      await _change(change, evenIfLost: evenIfLost);
      return true;
    } on KeyStoreProblem {
      _isBehind = true;
      _take(_withWhatIsLost(change(_kept)));
      return false;
    }
  }

  /// What is stored is older than [_kept], because the phone refused the last
  /// change.
  var _isBehind = false;

  /// Something else takes the place of what could not be read. A password in it
  /// may still work.
  _Kept _withWhatIsLost(_Kept next) =>
      (_isLost ? next.leftBehindAt('') : next).withoutWhatIsInUse;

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

/// A sign-in that worked, and its folder there. Two can have the same sign-in.
final class _Seat {
  _Seat(
    this.account, {
    this.path = nextcloudFolderName,
    this.isKnown = false,
    String? mark,
    this.turnsOn = false,
  }) : mark = mark ?? _newMark();

  static final _random = Random.secure();
  static String _newMark() =>
      base64UrlEncode([for (var i = 0; i < 12; i++) _random.nextInt(256)]);

  /// Throws a [FormatException] that says nothing about the content.
  factory _Seat.of(Object? json) => switch (json) {
    final Map<String, Object?> json => _Seat(
      NextcloudAccount.fromJson(json),
      path: switch (json['folder']) {
        null => nextcloudFolderName,
        final String path when isNextcloudPath(path) => path,
        // Another folder in its place would be an empty one.
        _ => throw const FormatException('No folder'),
      },
      isKnown: json['known'] == true,
      // Without one everything there is read again.
      mark: switch (json['mark']) {
        final String mark => mark,
        _ => null,
      },
      turnsOn: json['turns_on'] == true,
    ),
    _ => throw const FormatException('No sign-in'),
  };

  final NextcloudAccount account;

  /// See [NextcloudFolder.path].
  final String path;

  /// See [NextcloudFolder.isKnown].
  final bool isKnown;

  /// See [DistantPlace.mark]. Each sign-in has one of its own, and each folder.
  final String mark;

  /// The user wants the backup to go there, and it does not yet.
  final bool turnsOn;

  _Seat _with({bool? turnsOn, bool? isKnown, String? path}) => _Seat(
    account,
    path: path ?? this.path,
    isKnown: isKnown ?? this.isKnown,
    mark: mark,
    turnsOn: turnsOn ?? this.turnsOn,
  );

  /// To make backups there, see [ownFolderIn].
  _Seat get forBackup {
    final own = ownFolderIn(path);
    return own == path
        ? _with(turnsOn: true)
        : _Seat(account, path: own, turnsOn: true);
  }

  bool sharesPasswordWith(NextcloudAccount other) =>
      account.server == other.server &&
      account.appPassword == other.appPassword;

  bool isSameUserAs(NextcloudAccount other) =>
      account.server == other.server && account.userId == other.userId;

  Map<String, Object> toJson() => {
    ...account.toJson(),
    if (path != nextcloudFolderName) 'folder': path,
    if (isKnown) 'known': true,
    'mark': mark,
    if (turnsOn) 'turns_on': true,
  };
}

/// What lies in the secret storage, as JSON.
final class _Kept {
  const _Kept({
    this.account,
    this.visit,
    this.pending,
    this.pendingPath = nextcloudFolderName,
    this.pendingTurnsOn = false,
    this.leaving = const [],
    this.remains = const [],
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
    final waiting = json['pending'];
    PendingSignIn? pending;
    try {
      if (waiting is Map && !_isPath(waiting['folder'])) {
        throw const FormatException('No folder');
      }
      if (waiting != null) pending = PendingSignIn.fromJson(waiting);
    } on FormatException {
      // Only this one has to begin anew.
    }
    return _Kept(
      account: switch (json['account']) {
        null => null,
        final stored => _Seat.of(stored),
      },
      visit: switch (json['visit']) {
        null => null,
        final stored => _Seat.of(stored),
      },
      pending: pending,
      pendingPath: switch (waiting) {
        {'folder': final String path} when pending != null => path,
        _ => nextcloudFolderName,
      },
      pendingTurnsOn: waiting is Map && waiting['turns_on'] == true,
      leaving: [
        if (json['leaving'] case final List<Object?> all)
          for (final it in all) _Seat.of(it),
      ],
      remains: [
        if (json['remains'] case final List<Object?> all)
          ...all.whereType<String>(),
      ],
    );
  }

  static bool _isPath(Object? stored) =>
      stored == null || stored is String && isNextcloudPath(stored);

  /// That of the backup.
  final _Seat? account;

  /// The newest one, as long as it is not that of the backup.
  final _Seat? visit;
  final PendingSignIn? pending;

  /// The folder that [pending] is for.
  final String pendingPath;

  /// Only about [pending]: whoever signed in before may have wanted something
  /// else.
  final bool pendingTurnsOn;

  /// Their passwords still have to be taken back on the server.
  final List<_Seat> leaving;

  /// See [NextcloudAccess.remains].
  final List<String> remains;

  bool get isEmpty =>
      account == null &&
      visit == null &&
      pending == null &&
      leaving.isEmpty &&
      remains.isEmpty;

  _Kept leftBehindAt(String server) =>
      remains.contains(server) ? this : _withRemains([...remains, server]);
  _Kept dismissed(String server) => remains.contains(server)
      ? _withRemains([
          for (final it in remains)
            if (it != server) it,
        ])
      : this;
  _Kept _withRemains(List<String> remains) => _Kept(
    account: account,
    visit: visit,
    pending: pending,
    pendingPath: pendingPath,
    pendingTurnsOn: pendingTurnsOn,
    leaving: leaving,
    remains: remains,
  );

  _Kept waiting(PendingSignIn pending, String path, bool turnsOn) => _Kept(
    account: account,
    visit: visit,
    pending: pending,
    pendingPath: path,
    pendingTurnsOn: turnsOn,
    leaving: leaving,
    remains: remains,
  );
  _Kept answered(PendingSignIn pending) =>
      waiting(pending, pendingPath, pendingTurnsOn);

  /// One sign-in can be that of the backup and of a visit to another folder. As
  /// long as one of them needs its password, that does not go back; and never
  /// twice.
  _Kept get withoutWhatIsInUse {
    final needed = <_Seat>[];
    for (final it in leaving) {
      if (![
        ?account,
        ?visit,
        ...needed,
      ].any((other) => other.sharesPasswordWith(it.account))) {
        needed.add(it);
      }
    }
    return needed.length == leaving.length
        ? this
        : _with(account: account, visit: visit, leaving: needed);
  }

  /// Everything that is not about a sign-in that worked stays as it is.
  _Kept _with({
    required _Seat? account,
    required _Seat? visit,
    required List<_Seat> leaving,
  }) => _Kept(
    account: account,
    visit: visit,
    pending: pending,
    pendingPath: pendingPath,
    pendingTurnsOn: pendingTurnsOn,
    leaving: leaving,
    remains: remains,
  );

  _Kept movedTo(String path) => switch (account) {
    final account? => _with(
      account: _Seat(account.account, path: path, turnsOn: true),
      visit: visit,
      leaving: leaving,
    ),
    _ => this,
  };

  _Kept lookingInto(String path) {
    final newest = visit ?? account;
    if (newest == null || newest.path == path) return this;
    if (visit != null && account?.path == path) {
      // Back to that of the backup, if it is the same sign-in.
      if (account!.sharesPasswordWith(newest.account)) {
        return _with(account: account, visit: null, leaving: leaving);
      }
    }
    return _with(
      account: account,
      visit: _Seat(
        newest.account,
        path: path,
        turnsOn: visit?.turnsOn ?? false,
      ),
      leaving: leaving,
    );
  }

  /// The folder was seen, at this [path].
  _Kept knowing(String mark, String path) {
    _Seat? seen(_Seat? it) =>
        it?.mark == mark ? it!._with(isKnown: true, path: path) : it;
    return account?.mark == mark || visit?.mark == mark
        ? _with(account: seen(account), visit: seen(visit), leaving: leaving)
        : this;
  }

  /// A password that the server has given already has to go back.
  _Kept get withoutPending => _Kept(
    account: account,
    visit: visit,
    leaving: [
      ...leaving,
      if (pending?.answer case (
        :final server,
        :final loginName,
        :final appPassword,
      ))
        _Seat(
          NextcloudAccount(
            server: server,
            loginName: loginName,
            // Nobody knows it, and nobody needs it to give the password back.
            userId: '-',
            appPassword: appPassword,
          ),
        ),
    ],
    remains: remains,
  );

  _Kept signedIn(NextcloudAccount signedIn) {
    final account = this.account;
    final isSameUser = account?.isSameUserAs(signedIn) ?? false;
    _Seat seat(String path, {bool turnsOn = false}) => _Seat(
      signedIn,
      path: path,
      // Signing in again does not bring back a folder that was there.
      isKnown: [
        ?account,
        ?visit,
      ].any((it) => it.isKnown && it.path == path && it.isSameUserAs(signedIn)),
      turnsOn: turnsOn,
    );
    return !pendingTurnsOn && isSameUser
        ? _Kept(
            account: seat(account!.path, turnsOn: account.turnsOn),
            visit: pendingPath == account.path ? null : seat(pendingPath),
            leaving: [...leaving, account, ?visit],
            remains: remains,
          )
        : _Kept(
            account: account,
            visit: seat(pendingPath, turnsOn: pendingTurnsOn),
            leaving: [...leaving, ?visit],
            remains: remains,
          );
  }

  _Kept get takenOver => switch (visit) {
    final visit? when visit.turnsOn || account == null => _Kept(
      account: visit.forBackup,
      pending: pending,
      pendingPath: pendingPath,
      pendingTurnsOn: pendingTurnsOn,
      leaving: [...leaving, ?account],
      remains: remains,
    ),
    _ => this,
  };
  _Kept get turnedOn => switch (account) {
    final account? when account.turnsOn => _Kept(
      account: account._with(turnsOn: false),
      visit: visit,
      pending: pending,
      pendingPath: pendingPath,
      pendingTurnsOn: pendingTurnsOn,
      leaving: leaving,
      remains: remains,
    ),
    _ => this,
  };
  _Kept get left => account == null && visit == null
      ? this
      : _Kept(
          pending: pending,
          pendingPath: pendingPath,
          pendingTurnsOn: pendingTurnsOn,
          leaving: [...leaving, ?account, ?visit],
          remains: remains,
        );
  _Kept get withoutVisit => switch (visit) {
    final visit? when !visit.turnsOn => _Kept(
      account: account,
      pending: pending,
      pendingPath: pendingPath,
      pendingTurnsOn: pendingTurnsOn,
      leaving: [...leaving, visit],
      remains: remains,
    ),
    _ => this,
  };
  _Kept without(_Seat gone) => _Kept(
    account: account,
    visit: visit,
    pending: pending,
    pendingPath: pendingPath,
    pendingTurnsOn: pendingTurnsOn,
    leaving: [
      for (final it in leaving)
        if (it.mark != gone.mark) it,
    ],
    remains: remains,
  );

  Uint8List toBytes() => utf8.encode(
    jsonEncode({
      'account': ?account?.toJson(),
      'visit': ?visit?.toJson(),
      if (pending case final pending?)
        'pending': {
          ...pending.toJson(),
          if (pendingPath != nextcloudFolderName) 'folder': pendingPath,
          if (pendingTurnsOn) 'turns_on': true,
        },
      if (leaving.isNotEmpty)
        'leaving': [for (final it in leaving) it.toJson()],
      if (remains.isNotEmpty) 'remains': remains,
    }),
  );
}

final class _PlaceOfAccess implements DistantPlace {
  const _PlaceOfAccess(this._access, this._which);

  final NextcloudAccess _access;
  final _Seat? Function() _which;

  @override
  String get mark => _which()?.mark ?? '';
  @override
  Duration longest(int bytes) => NextcloudFolder.longestWith(bytes);
  @override
  Future<List<PlacedFile>> list() async =>
      (await _access._folder(_which)).list();
  @override
  Future<void> write(String name, File from) async =>
      (await _access._folder(_which)).write(name, from);
  @override
  Future<void> read(String name, File to) async =>
      (await _access._folder(_which)).read(name, to);
  @override
  Future<void> delete(String name) async =>
      (await _access._folder(_which)).delete(name);
}

/// Nobody is signed in.
final class _Nowhere implements DistantPlace {
  const _Nowhere();

  @override
  String get mark => '';
  @override
  Duration longest(int bytes) => NextcloudFolder.longestWith(bytes);
  @override
  Future<List<PlacedFile>> list() async => throw NextcloudAccess._gone;
  @override
  Future<void> write(String name, File from) async =>
      throw NextcloudAccess._gone;
  @override
  Future<void> read(String name, File to) async => throw NextcloudAccess._gone;
  @override
  Future<void> delete(String name) async => throw NextcloudAccess._gone;
}
