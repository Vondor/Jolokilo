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
    this.problem,
  });

  final Moment made;
  final int plans;
  final int workouts;

  /// Not one of the copies on the phone: then there is nothing in the app now
  /// that the folder does not have.
  final bool isFromFolder;

  /// Null if it worked. If not, nothing was changed.
  final RestoreProblemKind? problem;
}

/// Backs up by itself after each workout, into the folder the user picked, and
/// knows how that went. Off until the user turns it on.
///
/// Nothing waits for it, and nothing it does can fail a workout: it looks only
/// after something was stored. It compares the newest finished workout with
/// the one the last good backup had. So a backup that was cut off, because the
/// app was closed right after the workout, is made at the next start.
class BackupJob extends ChangeNotifier {
  BackupJob({
    required this._database,
    required this._now,
    this.backups,
    this.folder = const BackupFolder(),
  });

  /// `on`, `covers`: the newest workout and cardio entry in the last good
  /// backup, `waiting_since_utc_ms`: since when something waits to be backed
  /// up, `choosing`: Android's window was opened to turn it on or to move it.
  static const setting = 'backup';

  /// What a run in this folder is called in `backup_run`.
  static const _place = 'folder';

  /// After so long without a good backup the first page says so.
  static const patience = Duration(days: 7);

  /// How soon the same is tried again by itself while the app stays open.
  static const _tryAgainAfter = Duration(hours: 1);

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
  var _failedHere = false;
  (String key, DateTime at)? _tried;

  /// False until the first look into the database.
  bool get isRead => _isRead;
  var _isRead = false;

  bool get isOn => _stored.isOn;

  /// Also of a folder that was picked only to get a backup back.
  String? get folderName => _folderName;
  String? _folderName;
  var _knowsName = false;

  bool get isRunning => _running != null;
  Future<void>? _running;

  /// How many are in the folder, by their names. Null if nobody knows.
  int? get count => _count;
  int? _count;

  /// The last one that worked.
  BackupRun? get lastGood => _lastGood;

  /// The last one that was tried.
  BackupRun? get last => _damaged ?? _last;

  /// Why the last one failed; null if it worked or there was none.
  BackupFailure? get failure => switch (last) {
    null => null,
    final run => BackupFailure.of(run),
  };

  bool get isDatabaseDamaged => _damaged != null;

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
      if (after != null && after.problem == null && after.isFromFolder) {
        final key = await _newest();
        await _store((it) => it.isOn ? it.covered(key) : it);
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
    unawaited(_changes?.cancel());
    _changes = null;
  }

  var _isLooking = false;
  var _looksAgain = false;

  /// Reads how things are, and backs up if something waits for it.
  Future<void> look() async {
    if (backups == null || _isOver) return;
    _looksAgain = true;
    if (_isLooking) return;
    _isLooking = true;
    try {
      while (_looksAgain && !_isOver) {
        _looksAgain = false;
        await _lookOnce();
      }
    } catch (error, trace) {
      _report(error, trace);
    } finally {
      _isLooking = false;
    }
  }

  Future<void> _lookOnce() async {
    final backups = this.backups!;
    var stored = await _read();
    if (stored.isChoosing && !_isChoosing) {
      // Android had ended the app behind its window. The folder is stored
      // there if the user picked one.
      await _readName();
      stored = await _store(
        (it) => it.isOn || _folderName != null ? it.turnedOn : const _Stored(),
      );
    }
    if (stored.isOn && !_knowsName) await _readName();
    final last = await backups.lastRun(place: _place);
    final lastGood = await backups.lastGoodRun(place: _place);
    var isDue = false;
    String? key;
    if (stored.isOn) {
      key = await _newest();
      isDue = stored.covers != key;
      final since = stored.waitingSince;
      // Also if the clock was wrong and is right now.
      if (isDue && (since == null || since.isAfter(_now().utc))) {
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
    if (isDue && _running == null && _mayTry(key!) && !await _isTraining()) {
      if (!_isOver && _running == null) unawaited(backUp());
    }
  }

  bool _mayTry(String key) => switch (_tried) {
    (final tried, final at) when tried == key =>
      _now().utc.difference(at).abs() >= _tryAgainAfter,
    _ => true,
  };

  /// The next one comes at its end anyway.
  Future<bool> _isTraining() async => (await _database.read.sql(
    'SELECT 1 FROM workout w JOIN workout_exercise e ON e.workout_id = w.id '
    'JOIN logged_set s ON s.workout_exercise_id = e.id '
    "WHERE w.state = 'running' LIMIT 1",
  )).isNotEmpty;

  /// The newest finished workout and cardio entry, by the order they were
  /// stored in, not by the clock.
  Future<String> _newest() async =>
      (await _database.read.sql(
            "SELECT coalesce((SELECT id FROM workout WHERE state = 'finished' "
            "ORDER BY rowid DESC LIMIT 1), '') || ' ' || "
            'coalesce((SELECT id FROM cardio_entry '
            "ORDER BY rowid DESC LIMIT 1), '') AS newest",
          )).single.columns['newest']!
          as String;

  Future<void> _readName() async {
    try {
      _folderName = await folder.name();
      _knowsName = true;
    } on PlaceException catch (error, trace) {
      // The page says "folder" instead.
      _report(error, trace);
    }
  }

  /// Backs up now, once the one that may be running is done.
  Future<void> backUp() {
    final before = _running;
    late final Future<void> mine;
    mine = () async {
      if (before != null) await before;
      if (_isOver) return;
      try {
        final key = await _newest();
        _tried = (key, _now().utc);
        final run = await backups!.backUp(folder, placeName: _place);
        final failure = BackupFailure.of(run);
        _failedHere = failure != null;
        _damaged = failure == BackupFailure.databaseDamaged ? run : null;
        // Not if it was turned off meanwhile.
        if (failure == null) {
          await _store((it) => it.isOn ? it.covered(key) : it);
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
      if (_isOver) return;
      if (_damaged != null) return notifyListeners();
      await look();
      if (_running == null) await countThem();
    });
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
      if (goesThere) await _store((it) => it.choosing(isChoosing: true));
      final choice = await _choice();
      if (choice == FolderChoice.chosen) {
        await _readName();
        _count = null;
      }
      if (goesThere) {
        _stored = await _store(
          (it) => choice == FolderChoice.chosen
              ? it.turnedOn
              : it.choosing(isChoosing: false),
        );
        if (choice == FolderChoice.chosen) unawaited(backUp());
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
    unawaited(backUp());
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
    this.waitingSince,
    this.isChoosing = false,
  });

  /// Whatever can't be read means off.
  factory _Stored.of(Object? json) => switch (json) {
    final Map<String, Object?> json => _Stored(
      isOn: json['on'] == true,
      covers: switch (json['covers']) {
        final String key => key,
        _ => null,
      },
      waitingSince: switch (json['waiting_since_utc_ms']) {
        final int ms when ms.abs() < 1 << 48 =>
          DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
        _ => null,
      },
      isChoosing: json['choosing'] == true,
    ),
    _ => const _Stored(),
  };

  final bool isOn;
  final String? covers;
  final DateTime? waitingSince;
  final bool isChoosing;

  _Stored get turnedOn => const _Stored(isOn: true);
  _Stored covered(String key) =>
      _Stored(isOn: isOn, covers: key, isChoosing: isChoosing);
  _Stored waiting(DateTime since) => _Stored(
    isOn: isOn,
    covers: covers,
    waitingSince: since,
    isChoosing: isChoosing,
  );
  _Stored choosing({required bool isChoosing}) => _Stored(
    isOn: isOn,
    covers: covers,
    waitingSince: waitingSince,
    isChoosing: isChoosing,
  );

  /// Null, which is no row at all, if it was never turned on.
  Map<String, Object?>? get json => !isOn && !isChoosing
      ? null
      : {
          'on': isOn,
          'covers': ?covers,
          'waiting_since_utc_ms': ?waitingSince?.millisecondsSinceEpoch,
          if (isChoosing) 'choosing': true,
        };
}
