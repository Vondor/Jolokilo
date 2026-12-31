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
import 'stored.dart';

/// What became of getting a backup back. The app shows it once the database
/// is open again.
final class RestoreNote {
  const RestoreNote({
    required this.made,
    required this.plans,
    required this.workouts,
    required this.isFromFolder,
    this.weights = 0,
    this.problem,
    this.unusedKey,
  });

  final Moment made;
  final int plans;
  final int workouts;
  final int weights;

  /// Not one of the copies on the phone: then there is nothing in the app now
  /// that the folder does not have.
  final bool isFromFolder;

  /// Null if it worked. If not, nothing was changed.
  final RestoreProblemKind? problem;

  /// Of the backup, if it had a password and new ones here have none.
  final BackupKey? unusedKey;
}

/// Backs up by itself after each workout, into the folder the user picked, and
/// knows how that went. Off until the user turns it on.
///
/// Nothing waits for it, and nothing it does can fail a workout: it looks only
/// after something was stored. It compares what is there with what the last
/// good backup had. So a backup that was cut off, because the app was closed
/// right after the workout, is made at the next start.
///
/// A finished workout or cardio entry is backed up at once. Anything else, such
/// as a body weight or a plan, waits until nothing was changed for [quiet], and
/// comes at most once an hour, or at the next start.
class BackupJob extends ChangeNotifier {
  BackupJob({
    required this._database,
    required this._now,
    this.backups,
    this.folder = const BackupFolder(),
    this.quiet = const Duration(seconds: 20),
  });

  /// `on`, `covers`: what was in the last good backup, as [BackupContent],
  /// `covers_salt`: which key it needs, see [Backups.passwordState],
  /// `waiting_since_utc_ms`: since when something waits to be backed up,
  /// `choosing`: Android's window was opened to turn it on or to move it,
  /// `ask`: see [asks].
  static const setting = 'backup';

  /// What a run in this folder is called in `backup_run`.
  static const _place = 'folder';

  /// After so long without a good backup the first page says so.
  static const patience = Duration(days: 7);

  /// How soon the same is tried again by itself, and how often small changes
  /// are backed up.
  static const _atMostEvery = Duration(hours: 1);

  final Duration quiet;

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// Null in tests that have nothing to do with it: then it stays off.
  final Backups? backups;
  final BackupFolder folder;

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
  /// folder.
  ({BackupContent content, String name, String? salt})? _made;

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

  /// Goes up when another folder is picked: what was backed up then is not in
  /// this one.
  var _folders = 0;

  /// False until the first look into the database.
  bool get isRead => _isRead;
  var _isRead = false;

  bool get isOn => _stored.isOn;

  /// Something is not in the last good backup.
  bool get isWaiting => isOn && _isDue;

  /// The backup is off because the database was lost and an older one took its
  /// place, but the folder is still known: the user has to say whether it goes
  /// on. Until then the app asks at each start.
  bool get asks => !isOn && _stored.asks && _folderName != null;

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
        final content = await backups!.content();
        await _store(
          (it) => it.isOn ? it.covered(content.text, _password.salt) : it,
        );
      }
    } catch (error, trace) {
      _report(error, trace);
    }
    if (_isOver) return;
    await _changes?.cancel();
    _changes = _database.changes.listen((_) => unawaited(look()));
    await look();
  }

  /// With the app, before its database closes.
  void stop() {
    _isOver = true;
    _timer?.cancel();
    unawaited(_changes?.cancel());
    _changes = null;
  }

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
    var stored = await _read();
    if (stored.isChoosing && !_isChoosing) {
      // Android had ended the app behind its window. No folder was picked
      // before it opened, see [choose], so one that is there was picked in it.
      await _readName();
      stored = await _store(
        (it) => it.isOn
            ? it.turnedOn
            : it.asks
            ? it.choosing(isChoosing: false)
            : _folderName != null
            ? it.turnedOn
            : const _Stored(),
      );
    }
    if ((stored.isOn || stored.asks) && !_knowsName) await _readName();
    if (stored.asks && _knowsName && _folderName == null) {
      // The backup was off, or there is nowhere to go on.
      stored = await _store((it) => it.asks ? const _Stored() : it);
    }
    final last = await backups.lastRun(place: _place);
    final lastGood = await backups.lastGoodRun(place: _place);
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
    _stored = stored;
    _isDue = isDue;
    _last = last;
    _lastGood = lastGood;
    _isRead = true;
    notifyListeners();
    _timer?.cancel();
    if (content == null) return;
    if (_seen case final seen? when seen != content) _isChanging = true;
    _seen = content;
    if (_tried case (content: null, :final at)) {
      _tried = (content: content, at: at);
    }
    if (!isDue || _running != null) return;
    final wait = _waitFor(content);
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

  /// The first one into the folder that was just picked, once the one that may
  /// be running is done. If the same is in that folder already, because the
  /// backup was turned on twice, or off and on again, it needs no other one.
  Future<void> _backUpFirst() => _backUp(unless: _isInFolder);

  Future<bool> _isInFolder() async {
    final made = _made;
    if (made == null || made.salt != _password.salt) return false;
    try {
      if (await backups!.content() != made.content) return false;
    } catch (error, trace) {
      // Perhaps it is damaged. The backup finds that out.
      _report(error, trace);
      return false;
    }
    if (!await backups!.has(folder, made.name)) return false;
    await _store(
      (it) => it.isOn ? it.covered(made.content.text, made.salt) : it,
    );
    return true;
  }

  Future<void> _backUp({Future<bool> Function()? unless}) {
    final before = _running;
    _turns++;
    late final Future<void> mine;
    mine = () async {
      if (before != null) await before;
      if (_isOver) return;
      try {
        if (unless != null && await unless()) return;
        final folders = _folders;
        _tried = (content: _seen, at: _now().utc);
        _isChanging = false;
        _made = null;
        // What was entered while it began can be in it already.
        ({String content, String? salt})? held;
        final run = await backups!.backUp(
          folder,
          placeName: _place,
          onGood: (content, name, salt) {
            held = (content: content.text, salt: salt);
            _tried = (content: content, at: _tried!.at);
            _made = (content: content, name: name, salt: salt);
          },
        );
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
            (it) => it.isOn && folders == _folders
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
      if (_running == null) await countThem();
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

  /// Only for the number on the page.
  Future<void> countThem() async {
    if (!isOn || _isOver) return;
    int? count;
    try {
      count = await backups!.count(folder);
    } on PlaceException {
      // The page says why when something is really asked of the folder.
    }
    if (_isOver) return;
    _count = count;
    notifyListeners();
  }

  var _isChoosing = false;

  /// Opens Android's window for the folder. If the backup is on, or [turnOn],
  /// it goes there from now on, for the first time at once.
  Future<FolderChoice> choose({bool turnOn = false}) async {
    if (_isChoosing) return FolderChoice.cancelled;
    _isChoosing = true;
    try {
      final goesThere = turnOn || isOn;
      var canTell = true;
      if (goesThere && !isOn && !asks && await hasFolder()) {
        // Picked only to get a backup back. If Android ends the app behind the
        // window, nobody could tell it from one that is picked now.
        await forgetFolder();
        canTell = _folderName == null;
      }
      if (goesThere && canTell) {
        await _store((it) => it.choosing(isChoosing: true));
      }
      final choice = await _choice();
      if (choice == FolderChoice.chosen) {
        _folders++;
        await _readName();
        _count = null;
      }
      if (goesThere) {
        _stored = await _store(
          (it) => choice == FolderChoice.chosen
              ? it.turnedOn
              : it.choosing(isChoosing: false),
        );
        if (choice == FolderChoice.chosen) unawaited(_backUpFirst());
      }
      if (!_isOver) notifyListeners();
      return choice;
    } finally {
      _isChoosing = false;
    }
  }

  Future<FolderChoice> _choice() async {
    try {
      return await folder.choose();
    } on PlaceException catch (error, trace) {
      _report(error, trace);
      return FolderChoice.failed;
    }
  }

  /// Whether one is picked, also if the backup is off.
  Future<bool> hasFolder() async {
    await _readName();
    return _folderName != null;
  }

  /// For the folder that is picked already.
  Future<void> turnOnHere() async {
    _stored = await _store((it) => it.turnedOn);
    unawaited(_backUpFirst());
  }

  /// The files stay. Android gets the right to use the folder back.
  Future<void> turnOff() async {
    _stored = await _store((_) => const _Stored());
    _isDue = false;
    _failedHere = false;
    _count = null;
    notifyListeners();
    await forgetFolder();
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
    this.covers,
    this.coversSalt,
    this.waitingSince,
    this.isChoosing = false,
    this.asks = false,
  });

  /// Whatever can't be read means off.
  factory _Stored.of(Object? json) => switch (json) {
    final Map<String, Object?> json => _Stored(
      isOn: json['on'] == true,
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
    ),
    _ => const _Stored(),
  };

  final bool isOn;
  final String? covers;
  final String? coversSalt;
  final DateTime? waitingSince;
  final bool isChoosing;
  final bool asks;

  /// In a folder that was just picked nothing is backed up yet. What waited
  /// goes on waiting: only a good backup ends that.
  _Stored get turnedOn => _Stored(isOn: true, waitingSince: waitingSince);
  _Stored covered(String content, String? salt) => _Stored(
    isOn: isOn,
    covers: content,
    coversSalt: salt,
    isChoosing: isChoosing,
  );
  _Stored waiting(DateTime since) => _Stored(
    isOn: isOn,
    covers: covers,
    coversSalt: coversSalt,
    waitingSince: since,
    isChoosing: isChoosing,
  );
  _Stored choosing({required bool isChoosing}) => _Stored(
    isOn: isOn,
    covers: covers,
    coversSalt: coversSalt,
    waitingSince: waitingSince,
    isChoosing: isChoosing,
    asks: asks,
  );

  /// Null, which is no row at all, if it was never turned on.
  Map<String, Object?>? get json => !isOn && !isChoosing && !asks
      ? null
      : {
          'on': isOn,
          'covers': ?covers,
          'covers_salt': ?coversSalt,
          'waiting_since_utc_ms': ?waitingSince?.millisecondsSinceEpoch,
          if (isChoosing) 'choosing': true,
          if (asks) 'ask': true,
        };
}
