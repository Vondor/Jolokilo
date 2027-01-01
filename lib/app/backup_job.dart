// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/backup/backups.dart';
import '../data/database.dart';
import '../domain/model/day.dart';
import '../domain/model/moment.dart';
import '../domain/model/records.dart';
import '../platform/backup/backup_folder.dart';
import '../platform/backup/backup_place.dart';
import '../platform/backup/key_store.dart';
import '../platform/backup/nextcloud_access.dart';
import '../platform/backup/nextcloud_path.dart';
import '../platform/backup/nextcloud_sign_in.dart';
import 'stored.dart';

/// Where the backups go: to one place at a time.
enum BackupPlaceKind {
  /// A folder on the phone, see [BackupFolder].
  folder('folder'),

  /// Somebody's own, see [NextcloudAccess].
  nextcloud('nextcloud');

  const BackupPlaceKind(this.stored);

  /// In the setting and in `backup_run`. It never changes.
  final String stored;
}

/// What became of getting a backup back. The app shows it once the database
/// is open again.
final class RestoreNote {
  const RestoreNote({
    required this.made,
    required this.plans,
    required this.workouts,
    required this.isFromFolder,
    this.place = BackupPlaceKind.folder,
    this.isVisit = false,
    this.weights = 0,
    this.problem,
    this.unusedKey,
  });

  final Moment made;
  final int plans;
  final int workouts;
  final int weights;

  /// Not one of the copies on the phone: then there is nothing in the app now
  /// that the [place] does not have.
  final bool isFromFolder;

  /// Only if [isFromFolder], which is true for every place.
  final BackupPlaceKind place;

  /// It came from a place where the user only looked for it, while the backups
  /// go to another one: they may not have it.
  final bool isVisit;

  /// Null if it worked. If not, nothing was changed.
  final RestoreProblemKind? problem;

  /// Of the backup, if it had a password and new ones here have none.
  final BackupKey? unusedKey;
}

/// Backs up by itself after each workout, into the folder the user picked or
/// into their own Nextcloud, and knows how that went. Off until the user turns
/// it on.
///
/// Nothing waits for it, and nothing it does can fail a workout: it looks only
/// after something was stored. It compares what is there with what the last
/// good backup had. So a backup that was cut off, because the app was closed
/// right after the workout, is made at the next start.
///
/// A finished workout or cardio entry is backed up at once. Anything else, such
/// as a body weight or a plan, waits until nothing was changed for [quiet], and
/// comes at most once an hour, or at the next start.
///
/// **One place at a time.** Going to another one begins with a backup there.
/// The files in the old one stay, and the app gives up its right to it: the
/// folder goes back to Android, the app's password back to the Nextcloud.
///
/// **Without a network** nothing is wrong. [isOffline] says so, and it is tried
/// again at the next start, when the app comes to the front, and each hour.
class BackupJob extends ChangeNotifier {
  BackupJob({
    required this._database,
    required this._now,
    this.backups,
    this.folder = const BackupFolder(),
    NextcloudAccess? nextcloud,
    this.quiet = const Duration(seconds: 20),
  }) : nextcloud = nextcloud ?? NextcloudAccess(store: const NoKeyStore());

  /// `on`, `place`: a [BackupPlaceKind], missing for the folder,
  /// `covers`: what was in the last good backup, as [BackupContent],
  /// `covers_salt`: which key it needs, see [Backups.passwordState],
  /// `waiting_since_utc_ms`: since when something waits to be backed up,
  /// `choosing`: Android's window was opened to turn it on or to move it,
  /// `ask`: see [asks],
  /// `leaves`: it was turned off, and the app still has to give up its right to
  /// the places.
  static const setting = 'backup';

  /// After so long without a good backup the first page says so.
  static const patience = Duration(days: 7);

  /// How soon the same is tried again by itself, and how often small changes
  /// are backed up.
  static const _atMostEvery = Duration(hours: 1);

  /// How soon it is tried again without a network, if the app comes to the
  /// front.
  static const _backAfter = Duration(minutes: 1);

  final Duration quiet;

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// Null in tests that have nothing to do with it: then it stays off.
  final Backups? backups;
  final BackupFolder folder;

  /// Whoever listens to this job hears its changes, too.
  final NextcloudAccess nextcloud;

  StreamSubscription<void>? _changes;
  var _isOver = false;

  var _stored = const _Stored();
  var _isDue = false;
  BackupRun? _last;
  BackupRun? _lastGood;

  /// The database is damaged. That is not stored, nothing is any more.
  BackupRun? _damaged;

  /// One failed since the app started, or the last one before that was cut off.
  var _failedHere = false;

  /// What the last one tried to back up; null if it failed before that was
  /// known.
  ({BackupContent? content, DateTime at})? _tried;

  /// The last one since the app started, if it was good, and its name in the
  /// folder. [DistantPlace.mark] is null for a folder on the phone.
  ({BackupContent content, String name, String? salt, String? mark})? _made;

  /// Not read again each time something is stored: only this object changes it,
  /// and if the key can't be used any more, the next backup finds out.
  PasswordInForce _password = (state: BackupPasswordState.off, salt: null);

  /// Goes up when one begins and when one ends. What was read across that is
  /// not compared: it can be from before and what is covered from after it.
  var _turns = 0;

  /// For the next try by itself.
  Timer? _timer;
  BackupContent? _seen;
  var _isChanging = false;

  /// Goes up when another place is picked: what was backed up then is not in
  /// this one. Also once that is stored: what was read before is old then.
  var _moves = 0;

  /// Where it goes while it is on. Only this object changes it.
  var _goesTo = BackupPlaceKind.folder;

  /// Where the backups go or, while the backup is off, where they would go:
  /// there is at most one place then that is known.
  BackupPlaceKind get place => isOn
      ? _goesTo
      : _folderName == null && nextcloud.isSignedIn
      ? BackupPlaceKind.nextcloud
      : BackupPlaceKind.folder;

  /// The [place] itself, to look at what is there and to get it back. Somebody
  /// who only visits another Nextcloud looks at [NextcloudAccess.place].
  BackupPlace get files =>
      !isOn && place == BackupPlaceKind.nextcloud ? nextcloud.place : _files;

  /// Where it goes while it is on.
  BackupPlace get _files => switch (_goesTo) {
    BackupPlaceKind.folder => folder,
    BackupPlaceKind.nextcloud => nextcloud.backupPlace,
  };

  /// False until the first look into the database.
  bool get isRead => _isRead;
  var _isRead = false;

  bool get isOn => _stored.isOn;

  /// Something is not in the last good backup.
  bool get isWaiting => isOn && _isDue;

  /// The backup is off because the database was lost and an older one took its
  /// place, but the [place] is still known: the user has to say whether it goes
  /// on. Until then the app asks at each start.
  bool get asks => !isOn && _stored.asks && _knowsPlace;

  bool get _knowsPlace => _folderName != null || nextcloud.isSignedIn;

  /// Also of a folder that was picked only to get a backup back.
  String? get folderName => _folderName;
  String? _folderName;
  var _knowsName = false;

  /// Until it is known how it went.
  bool get isRunning => _running != null || _isEnding;
  var _isEnding = false;
  Future<void>? _running;

  /// How many are in the folder, by their names. Null if nobody knows.
  int? get count => _count;
  int? _count;

  /// The last one that worked.
  BackupRun? get lastGood => _lastGood;

  /// The last one that was tried.
  BackupRun? get last => _damaged ?? _last;

  /// Why the last one failed; null if it worked or there was none. Without its
  /// password the next one would fail, so nothing says that all is well.
  BackupFailure? get failure => switch (last) {
    _ when _damaged == null && needsPassword => BackupFailure.passwordGone,
    null => null,
    final run => BackupFailure.of(run),
  };

  /// Also if it was cut off, then there is no [failure].
  bool get hasFailed => _failedHere || failure != null;

  /// The last one failed only because the Nextcloud could not be reached. Then
  /// [hasFailed] is true as well, but nobody has to do anything.
  bool get isOffline => failure == BackupFailure.placeOffline;

  /// The sign-in works, but not the folder there: another one helps, see
  /// [useFolderThere].
  bool get needsFolderThere => switch (failure) {
    BackupFailure.placeMissing ||
    BackupFailure.placeNoFolder ||
    BackupFailure.placeReadOnly => true,
    _ => false,
  };

  bool get isDatabaseDamaged => _damaged != null;

  BackupPasswordState get password => _password.state;

  /// There are no backups until the user enters a password again. This can't
  /// wait for a week: trying again by itself does not help.
  bool get needsPassword => isOn && password == BackupPasswordState.gone;

  /// For how many days nothing was backed up although something waits for it
  /// and it was tried; null within the first week.
  int? get daysWithout {
    final since = _stored.waitingSince;
    if (!isOn || !_isDue || !_failedHere || since == null) return null;
    final now = _now();
    if (now.utc.difference(since) < patience) return null;
    final day = _lastGood?.when.day ?? Moment.here(since).day;
    return max(patience.inDays, daysSince(day, today: now.day));
  }

  /// Called once, when the app is there.
  Future<void> start({RestoreNote? after}) async {
    if (backups == null) return;
    _isOver = false;
    try {
      _failedHere = backups!.wasCutOff;
      try {
        _password = await backups!.passwordState(repair: true);
      } catch (error, trace) {
        // What it says is more important than the repair.
        _report(error, trace);
        await _readPassword();
      }
      if (after != null && after.problem == null && after.isFromFolder) {
        // Another Nextcloud than that of the backup may be where it came from.
        // Then one more there does no harm, and one too few would.
        final content = await backups!.content();
        await _store(
          (it) =>
              it.isOn &&
                  !after.isVisit &&
                  it.place == BackupPlaceKind.folder &&
                  after.place == BackupPlaceKind.folder
              ? it.covered(content.text, _password.salt)
              : it,
        );
      }
      await nextcloud.read();
    } catch (error, trace) {
      _report(error, trace);
    }
    if (_isOver) return;
    await _changes?.cancel();
    _changes = _database.changes.listen((_) => unawaited(look()));
    nextcloud
      ..removeListener(_tell)
      ..addListener(_tell);
    await look();
    unawaited(_goOnWithPlaces());
  }

  void _tell() {
    if (!_isOver) notifyListeners();
  }

  /// Whatever was under way when the app ended: leaving a place, or a sign-in.
  Future<void> _goOnWithPlaces() async {
    try {
      if (!isOn && _stored.leaves) return await _leaveAll();
      unawaited(nextcloud.finishLeaving());
      if (nextcloud.wantsBackup) {
        await _useNextcloud();
      } else if (isOn && !nextcloud.isWaiting) {
        await _leaveOthers();
      }
      final before = nextcloud.backupPlace.mark;
      if (nextcloud.isWaiting && await nextcloud.goOn() == null && !_isOver) {
        await _useNextcloud(before);
      }
    } catch (error, trace) {
      _report(error, trace);
    }
  }

  /// With the app, before its database closes.
  void stop() {
    _isOver = true;
    nextcloud.removeListener(_tell);
    _timer?.cancel();
    unawaited(_changes?.cancel());
    _changes = null;
  }

  /// When the app comes to the front.
  Future<void> comeBack() {
    final tried = _tried?.at;
    if (isOffline &&
        tried != null &&
        _now().utc.difference(tried).abs() >= _backAfter) {
      _triesNow = true;
    }
    // Its answer may be lost with the app, so nobody should have to ask for it.
    if (nextcloud.isWaiting && nextcloud.problem == SignInProblem.offline) {
      unawaited(goOnWithSignIn());
    }
    return look();
  }

  var _triesNow = false;

  Future<void>? _looking;
  var _looksAgain = false;

  /// Reads how things are, and backs up if something waits for it. Ends when
  /// all that was stored before the call is known.
  Future<void> look() async {
    if (backups == null || _isOver) return;
    _looksAgain = true;
    await (_looking ??= _lookAll());
  }

  Future<void> _lookAll() async {
    try {
      while (_looksAgain && !_isOver) {
        _looksAgain = false;
        await _lookOnce();
      }
    } catch (error, trace) {
      _report(error, trace);
    } finally {
      _looking = null;
    }
  }

  Future<void> _lookOnce() async {
    final backups = this.backups!;
    final turns = _turns;
    final moves = _moves;
    var stored = await _read();
    if (stored.isChoosing && !_isChoosing) {
      // Android had ended the app behind its window. No folder was picked
      // before it opened, see [choose], so one that is there was picked in it.
      await _readName();
      stored = await _store(
        (it) => it.isOn
            // Nobody knows a folder while the backups go elsewhere.
            ? it.place == BackupPlaceKind.folder || _folderName != null
                  ? it.turnedOnIn(BackupPlaceKind.folder)
                  : it.choosing(isChoosing: false)
            : it.asks
            ? it.choosing(isChoosing: false)
            : _folderName != null
            ? it.turnedOnIn(BackupPlaceKind.folder)
            : _Stored(leaves: it.leaves),
      );
    }
    if ((stored.isOn || stored.asks) && !_knowsName) await _readName();
    if (stored.asks &&
        _knowsName &&
        nextcloud.isRead &&
        !nextcloud.isLost &&
        !nextcloud.isWaiting &&
        !_knowsPlace) {
      // The backup was off, or there is nowhere to go on.
      stored = await _store((it) => it.asks ? const _Stored() : it);
    }
    final last = await backups.lastRun(place: stored.place.stored);
    final lastGood = await backups.lastGoodRun(place: stored.place.stored);
    final isTraining = stored.isOn && await _isTraining();
    var isDue = false;
    BackupContent? content;
    if (stored.isOn) {
      // Counting is not worth it after each set: it is something new anyway.
      // Nor while a backup runs: at its end the app looks again.
      if (!isTraining && _running == null) content = await backups.content();
      if (turns != _turns) {
        _looksAgain = true;
        return;
      }
      isDue = switch (content) {
        null => isTraining || _isDue || stored.covers == null,
        final content => stored.covers != content.text,
      };
      // Or the last one has another password, or none.
      isDue = isDue || stored.coversSalt != _password.salt;
      final since = stored.waitingSince;
      if (!isDue) {
        // What was new is as it was before, so nothing waits.
        if (since != null && content != null) {
          final covers = content.text;
          stored = await _store(
            (it) => it.isOn ? it.covered(covers, it.coversSalt) : it,
          );
        }
      } else if (since == null || since.isAfter(_now().utc)) {
        // Also if the clock was wrong and is right now.
        stored = await _store((it) => it.isOn ? it.waiting(_now().utc) : it);
      }
    }
    if (_isOver) return;
    if (moves != _moves) {
      _looksAgain = true;
      return;
    }
    _stored = stored;
    _goesTo = stored.place;
    _isDue = isDue;
    _last = last;
    _lastGood = lastGood;
    _isRead = true;
    notifyListeners();
    _timer?.cancel();
    if (!isDue) _triesNow = false;
    if (content == null) return;
    if (_seen case final seen? when seen != content) _isChanging = true;
    _seen = content;
    if (_tried case (content: null, :final at)) {
      _tried = (content: content, at: at);
    }
    if (!isDue || _running != null) return;
    final wait = _triesNow ? Duration.zero : _waitFor(content);
    if (wait > Duration.zero) {
      _timer = Timer(wait, () {
        _isChanging = false;
        unawaited(look());
      });
    } else {
      unawaited(backUp());
    }
  }

  /// How long until [content] is backed up by itself.
  Duration _waitFor(BackupContent content) {
    final now = _now().utc;
    // Either way, in case the clock was changed.
    Duration rest(DateTime? since) => switch (since) {
      null => Duration.zero,
      _ => _atMostEvery - now.difference(since).abs(),
    };
    final covers = _stored.covers;
    if (covers == null ||
        _stored.coversSalt != _password.salt ||
        BackupContent(covers).newest != content.newest) {
      // A workout goes at once, and again only after a while.
      return _tried?.content?.newest == content.newest
          ? rest(_tried!.at)
          : Duration.zero;
    }
    // Somebody who changes a plan does it with many taps, and ten backups of
    // one evening would push out those of ten workouts.
    final wait = rest(_tried?.at ?? _lastGood?.when.utc);
    return _isChanging && wait < quiet ? quiet : wait;
  }

  /// The next one comes at its end anyway.
  Future<bool> _isTraining() async => (await _database.read.sql(
    'SELECT 1 FROM workout w JOIN workout_exercise e ON e.workout_id = w.id '
    'JOIN logged_set s ON s.workout_exercise_id = e.id '
    "WHERE w.state = 'running' LIMIT 1",
  )).isNotEmpty;

  Future<void> _readName() async {
    _knowsName = false;
    try {
      _folderName = await folder.name();
      _knowsName = true;
    } on PlaceException catch (error, trace) {
      // The page says "folder" instead.
      _report(error, trace);
    }
  }

  /// Backs up now. Does nothing more if one is running: what is stored after it
  /// began is looked at when it ends.
  Future<void> backUp() => _running ?? _backUp();

  /// The first one into the place that was just picked, once the one that may
  /// be running is done. If the same is in that place already, because the
  /// backup was turned on twice, or off and on again, it needs no other one.
  Future<void> _backUpFirst() => _backUp(unless: _isThere);

  Future<bool> _isThere() async {
    final made = _made;
    if (made == null || made.salt != _password.salt) return false;
    // At another Nextcloud, or after another sign-in, a file with that name is
    // not the one that was read back.
    if (made.mark != _markOf(_files)) return false;
    try {
      if (await backups!.content() != made.content) return false;
    } catch (error, trace) {
      // Perhaps it is damaged. The backup finds that out.
      _report(error, trace);
      return false;
    }
    if (!await backups!.has(_files, made.name)) return false;
    await _store(
      (it) => it.isOn ? it.covered(made.content.text, made.salt) : it,
    );
    return true;
  }

  static String? _markOf(BackupPlace place) =>
      place is DistantPlace ? place.mark : null;

  Future<void> _backUp({Future<bool> Function()? unless}) {
    final before = _running;
    _turns++;
    late final Future<void> mine;
    mine = () async {
      if (before != null) {
        await before;
        // Turned off while it waited.
        if (!isOn) return;
      }
      if (_isOver) return;
      try {
        if (unless != null && await unless()) return;
        final moves = _moves;
        final place = _goesTo;
        _triesNow = false;
        _tried = (content: _seen, at: _now().utc);
        _isChanging = false;
        _made = null;
        // What was entered while it began can be in it already.
        ({String content, String? salt})? held;
        Future<BackupRun> make(BackupPlace at) => backups!.backUp(
          at,
          placeName: place.stored,
          onGood: (content, name, salt) {
            held = (content: content.text, salt: salt);
            _tried = (content: content, at: _tried!.at);
            _made = (
              content: content,
              name: name,
              salt: salt,
              mark: _markOf(at),
            );
          },
        );
        // From here on it keeps the place it began with: it also deletes there
        // what is too old, and that must not be done at another one.
        final run = await switch (place) {
          BackupPlaceKind.folder => make(folder),
          BackupPlaceKind.nextcloud => nextcloud.useForBackup(make),
        };
        final failure = BackupFailure.of(run);
        _failedHere = failure != null;
        _damaged = failure == BackupFailure.databaseDamaged ? run : null;
        // The key can be back too: nobody knows why it was gone.
        final isGone = failure == BackupFailure.passwordGone;
        if (isGone != (password == BackupPasswordState.gone)) {
          await _readPassword();
        }
        // Not if it was turned off or moved meanwhile.
        if (failure == null && held != null) {
          await _store(
            (it) => it.isOn && moves == _moves
                ? it.covered(held!.content, held!.salt)
                : it,
          );
        }
      } catch (error, trace) {
        _failedHere = true;
        _report(error, trace);
      }
    }();
    _running = mine;
    if (!_isOver) notifyListeners();
    return mine.whenComplete(() async {
      if (_running == mine) _running = null;
      _turns++;
      if (_isOver) return;
      if (_damaged != null) return notifyListeners();
      _isEnding = true;
      try {
        await look();
      } finally {
        _isEnding = false;
        if (!_isOver) notifyListeners();
      }
      if (_running == null) await _countThem();
    });
  }

  Future<void> _readPassword() async =>
      _password = await backups!.passwordState();

  /// Every backup from now on has the password [prepared], see
  /// [Backups.preparePassword], and the first one is made at once if the backup
  /// is on. Throws if the phone can't store it, see [Backups.setPassword].
  Future<void> setPassword(String prepared) =>
      _changePassword(() => backups!.setPassword(prepared));

  /// Every backup from now on has none.
  Future<void> removePassword() => _changePassword(backups!.removePassword);

  /// The same with the password of the backup that was just restored, see
  /// [RestoreNote.unusedKey].
  Future<void> usePassword(BackupKey key) =>
      _changePassword(() => backups!.usePassword(key));

  Future<void> _changePassword(
    Future<PasswordInForce> Function() change,
  ) async {
    try {
      _password = await change();
    } catch (_) {
      try {
        await _readPassword();
      } catch (error, trace) {
        _report(error, trace);
      }
      rethrow;
    } finally {
      if (!_isOver) notifyListeners();
    }
    // Not only once something new is stored: the user wants the next file to
    // be the way they just said, and to see that it is.
    if (isOn && !_isOver) unawaited(_backUp());
  }

  /// For the number on the page. If that shows that the folder is gone, or is
  /// there again, the next backup runs at once: the page must not go on saying
  /// what is wrong by now, and how that one went stays known.
  Future<void> countThem() async {
    final isLost = await _countThem();
    if (isLost == null || _running != null || !isOn || _isOver) return;
    final saysLost =
        failure == BackupFailure.placeMissing ||
        failure == BackupFailure.placeNoFolder;
    if (isLost != saysLost) unawaited(_backUp());
  }

  /// Whether the folder that was there is gone. Null if nobody knows.
  Future<bool?> _countThem() async {
    if (!isOn || _isOver) return null;
    final moves = _moves;
    var isLost = false;
    int? count;
    try {
      count = await backups!.count(_files);
    } on PlaceException catch (error) {
      // Of the rest the page says why when something is really asked of it.
      isLost = const {
        PlaceProblem.missing,
        PlaceProblem.noFolder,
      }.contains(error.problem);
    }
    if (_isOver || !isOn || moves != _moves) return null;
    _count = count;
    notifyListeners();
    return isLost || count != null ? isLost : null;
  }

  var _isChoosing = false;

  /// The same only for [BackupFolder.visit].
  var _isChoosingVisit = false;

  /// Opens Android's window for the folder. With [turnOn] the backup goes there
  /// from now on, for the first time at once. Otherwise it is only to get a
  /// backup back, from [folderToLook]: a backup that is on goes on where it is,
  /// and [endVisit] gives the folder back.
  Future<FolderChoice> choose({bool turnOn = false}) async {
    if (_isChoosing) return FolderChoice.cancelled;
    _isChoosing = true;
    try {
      if (isOn && !turnOn) {
        _isChoosingVisit = true;
        final choice = await _choice(folder.visit);
        // Nobody could tell where a backup would come from.
        if (choice == FolderChoice.chosen) unawaited(nextcloud.endVisit());
        return choice;
      }
      var canTell = true;
      final isElsewhere = isOn && _goesTo != BackupPlaceKind.folder;
      if (turnOn && (!isOn && !asks || isElsewhere) && await hasFolder()) {
        // Picked only to get a backup back. If Android ends the app behind the
        // window, nobody could tell it from one that is picked now.
        await forgetFolder();
        canTell = _folderName == null;
      }
      if (turnOn && canTell) {
        await _store((it) => it.choosing(isChoosing: true));
      }
      final choice = await _choice(folder);
      if (choice == FolderChoice.chosen) {
        if (turnOn) {
          _moves++;
          _count = null;
        }
        await _readName();
      }
      if (turnOn) {
        if (choice == FolderChoice.chosen) {
          await _turnOnIn(BackupPlaceKind.folder);
        } else {
          _stored = await _store((it) => it.choosing(isChoosing: false));
        }
      } else if (choice == FolderChoice.chosen) {
        // Nobody could tell where a backup would come from.
        unawaited(nextcloud.leave(onForgotten: _hasLeft));
      }
      if (!_isOver) notifyListeners();
      return choice;
    } finally {
      _isChoosing = _isChoosingVisit = false;
    }
  }

  /// Where to look for a backup after [choose] without `turnOn`. While the
  /// backup is on this is never the [folder] it goes into.
  BackupFolder get folderToLook => isOn ? folder.visit : folder;

  static Future<FolderChoice> _choice(BackupFolder folder) async {
    try {
      return await folder.choose();
    } on PlaceException catch (error, trace) {
      reportToConsole(error, trace);
      return FolderChoice.failed;
    }
  }

  /// Stores that the backup is on and goes there, makes the first one, and
  /// leaves the other place behind.
  Future<void> _turnOnIn(BackupPlaceKind place) async {
    _moves++;
    _count = null;
    final isCloud = place == BackupPlaceKind.nextcloud;
    // First this: if the app ends now, `wantsBackup` makes the next start do
    // the rest. The other way round nothing would show that it did not happen.
    if (isCloud) await nextcloud.takeOver();
    _stored = await _store((it) => it.turnedOnIn(place));
    _goesTo = place;
    _moves++;
    if (isCloud) await nextcloud.isTurnedOn();
    final before = _running;
    unawaited(_backUpFirst());
    unawaited(_leaveOthers(after: before));
  }

  /// Gives up the right to the places where no backups go, [after] the one that
  /// may still be on its way there.
  Future<void> _leaveOthers({Future<void>? after}) async {
    await _forgetVisit();
    switch (_goesTo) {
      case BackupPlaceKind.folder:
        if (nextcloud.isSignedIn || nextcloud.isWaiting || nextcloud.isLost) {
          await nextcloud.leave();
        }
      case BackupPlaceKind.nextcloud:
        unawaited(nextcloud.endVisit());
        await after;
        // Not if the user has gone back to it meanwhile.
        if (!isOn || _goesTo != BackupPlaceKind.nextcloud) return;
        if (!_isChoosing && await hasFolder()) await forgetFolder();
        _tell();
    }
  }

  /// Gives back what was picked only to get a backup back while the backup goes
  /// somewhere else: a folder, or a sign-in to a Nextcloud. For a page that
  /// closes; it need not wait. While the backup is off this does nothing: the
  /// place stays known, and the user may turn it on there.
  Future<void> endVisit() async {
    if (!isOn) return;
    unawaited(nextcloud.endVisit());
    await _forgetVisit();
    _tell();
  }

  Future<void> _forgetVisit() async {
    if (_isChoosingVisit) return;
    try {
      if (await folder.visit.name() != null) await folder.visit.forget();
    } on PlaceException catch (error, trace) {
      _report(error, trace);
    }
  }

  /// Signs in to the Nextcloud at the address that somebody [typed]: opens its
  /// page in the browser and waits until they have agreed there. Null if that
  /// worked, and [SignInProblem.cancelled] also if another sign-in took over.
  ///
  /// With [turnOn] the backup goes there from then on, for the first time at
  /// once. Without, it is only to get a backup back from
  /// [NextcloudAccess.place]: a backup that is on stays where it is, also at
  /// another Nextcloud, and [endVisit] gives the new sign-in back. Only if it is
  /// the same user of the same server, the backup goes on with the new one, in
  /// its own folder.
  ///
  /// The [folder] is as [nextcloudPath] makes it. Another one in the same
  /// Nextcloud is another place for the backup like another server.
  ///
  /// The page need not wait: `nextcloud` says how far it is. If Android ends the
  /// app meanwhile, the next start goes on with it, also with [turnOn].
  Future<SignInProblem?> signInToNextcloud(
    String typed, {
    String folder = nextcloudFolderName,
    bool turnOn = false,
  }) => _usedAfter(
    nextcloud.signIn(typed, folder: folder, turnOn: turnOn, onKept: _hasLeft),
  );

  /// The backup goes into another [folder] of the same Nextcloud from now on,
  /// with the sign-in there is, and begins with one there. What is in the old
  /// folder stays. The same one again is made anew if it is gone. Throws a
  /// [KeyStoreProblem] if the phone can't store it; then nothing changes.
  Future<void> useFolderThere(String folder) async {
    await nextcloud.moveTo(folder);
    if (!_isOver && nextcloud.wantsBackup) await _useNextcloud();
  }

  /// Goes on with the one that ended with [SignInProblem.offline].
  Future<SignInProblem?> goOnWithSignIn() => _usedAfter(nextcloud.goOn());

  Future<SignInProblem?> _usedAfter(Future<SignInProblem?> signIn) async {
    final before = nextcloud.backupPlace.mark;
    final problem = await signIn;
    // A page may wait for it for longer than this object is in use.
    if (problem == null && !_isOver) await _useNextcloud(before);
    return problem;
  }

  /// After a sign-in. [before] is the [DistantPlace.mark] that the backup had.
  Future<void> _useNextcloud([String? before]) async {
    final isRenewed =
        isOn &&
        _goesTo == BackupPlaceKind.nextcloud &&
        before != null &&
        nextcloud.backupPlace.mark != before;
    if (nextcloud.wantsBackup || isRenewed && !nextcloud.isVisiting) {
      await _turnOnIn(BackupPlaceKind.nextcloud);
    } else {
      // The same user, who looks into another folder: that goes on.
      if (isRenewed) unawaited(_backUp());
      // Nobody could tell where a backup would come from.
      await (isOn ? _forgetVisit() : forgetFolder());
    }
    _tell();
  }

  /// Whether the place of the backups is known, also if the backup is off: a
  /// folder is picked, or the app is signed in.
  Future<bool> hasPlace() async => await hasFolder() || nextcloud.isSignedIn;

  /// Whether a folder is picked, also if the backup is off.
  Future<bool> hasFolder() async {
    await _readName();
    return _folderName != null;
  }

  /// For the screen: the Nextcloud of the [place]. Null if that is a folder, or
  /// if the phone lost the sign-in and nobody knows the server.
  String? get serverName => place == BackupPlaceKind.folder
      ? null
      : isOn
      ? nextcloud.server
      : nextcloud.placeServer;

  /// The folder there where the backups go, or would go, such as
  /// `Backups/Jolokilo`. Null with [serverName].
  String? get folderThere => place == BackupPlaceKind.folder
      ? null
      : isOn
      ? nextcloud.folder
      : nextcloud.placeFolderForBackup;

  /// For the [place] that is known already.
  Future<void> turnOnHere() => _turnOnIn(place);

  /// The files stay. Android gets the right to use the folder back, and the
  /// Nextcloud the app's password, see [NextcloudAccess.remains].
  ///
  /// It is off almost at once, and listeners hear that. No page should wait for
  /// the end of this: a backup on its way to a Nextcloud may end first, and
  /// without a network the server is asked in vain. That can take minutes.
  Future<void> turnOff() async {
    _moves++;
    _stored = await _store((_) => const _Stored(leaves: true));
    _goesTo = BackupPlaceKind.folder;
    _moves++;
    _isDue = false;
    _failedHere = false;
    _count = null;
    notifyListeners();
    await _leaveAll();
  }

  /// After it was turned off. If the app ends in the middle, the next start
  /// does it once more.
  Future<void> _leaveAll() async {
    await forgetFolder();
    await _forgetVisit();
    await nextcloud.leave(onForgotten: _hasLeft);
  }

  /// The secret storage knows what has to be given back. Without this the next
  /// start would leave everything once more, also what the user has picked or
  /// begun since.
  Future<void> _hasLeft() async {
    if (!_stored.leaves) return;
    final stored = await _store((it) => it.left);
    if (!isOn && !stored.isOn) _stored = stored;
  }

  Future<void> forgetFolder() async {
    try {
      await folder.forget();
      _folderName = null;
    } on PlaceException catch (error, trace) {
      _report(error, trace);
    }
  }

  Future<_Stored> _read() async =>
      _Stored.of(await _database.read.setting(setting));

  /// Reads and writes in one step, and writes only a change: every write makes
  /// all pages read again, this one too.
  Future<_Stored> _store(_Stored Function(_Stored now) change) async {
    final before = await _read();
    if (mapEquals(change(before).json, before.json)) return before;
    late _Stored after;
    await _database.write((writer) async {
      after = change(_Stored.of(await writer.setting(setting)));
      await writer.setSetting(setting, after.json);
    });
    return after;
  }

  void _report(Object error, StackTrace trace) {
    // Whoever still reads while the app closes its database gets an error.
    if (!_isOver) reportToConsole(error, trace);
  }
}

final class _Stored {
  const _Stored({
    this.isOn = false,
    this.place = BackupPlaceKind.folder,
    this.covers,
    this.coversSalt,
    this.waitingSince,
    this.isChoosing = false,
    this.asks = false,
    this.leaves = false,
  });

  /// Whatever can't be read means off.
  factory _Stored.of(Object? json) => switch (json) {
    final Map<String, Object?> json => _Stored(
      isOn: json['on'] == true,
      place: BackupPlaceKind.values.firstWhere(
        (it) => it.stored == json['place'],
        orElse: () => BackupPlaceKind.folder,
      ),
      covers: switch (json['covers']) {
        final String key => key,
        _ => null,
      },
      coversSalt: switch (json['covers_salt']) {
        final String salt => salt,
        _ => null,
      },
      waitingSince: switch (json['waiting_since_utc_ms']) {
        final int ms when ms.abs() < 1 << 48 =>
          DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
        _ => null,
      },
      isChoosing: json['choosing'] == true,
      asks: json['ask'] == true,
      leaves: json['leaves'] == true,
    ),
    _ => const _Stored(),
  };

  final bool isOn;
  final BackupPlaceKind place;
  final String? covers;
  final String? coversSalt;
  final DateTime? waitingSince;
  final bool isChoosing;
  final bool asks;
  final bool leaves;

  /// In a place that was just picked nothing is backed up yet. What waited
  /// goes on waiting: only a good backup ends that.
  _Stored turnedOnIn(BackupPlaceKind place) =>
      _Stored(isOn: true, place: place, waitingSince: waitingSince);
  _Stored covered(String content, String? salt) => _Stored(
    isOn: isOn,
    place: place,
    covers: content,
    coversSalt: salt,
    isChoosing: isChoosing,
  );
  _Stored waiting(DateTime since) => _Stored(
    isOn: isOn,
    place: place,
    covers: covers,
    coversSalt: coversSalt,
    waitingSince: since,
    isChoosing: isChoosing,
  );
  _Stored choosing({required bool isChoosing}) => _Stored(
    isOn: isOn,
    place: place,
    covers: covers,
    coversSalt: coversSalt,
    waitingSince: waitingSince,
    isChoosing: isChoosing,
    asks: asks,
    leaves: leaves,
  );
  _Stored get left =>
      leaves ? _Stored(isChoosing: isChoosing, asks: asks) : this;

  /// Null, which is no row at all, if it was never turned on.
  Map<String, Object?>? get json => !isOn && !isChoosing && !asks && !leaves
      ? null
      : {
          'on': isOn,
          if (place != BackupPlaceKind.folder) 'place': place.stored,
          'covers': ?covers,
          'covers_salt': ?coversSalt,
          'waiting_since_utc_ms': ?waitingSince?.millisecondsSinceEpoch,
          if (isChoosing) 'choosing': true,
          if (asks) 'ask': true,
          if (leaves) 'leaves': true,
        };
}
