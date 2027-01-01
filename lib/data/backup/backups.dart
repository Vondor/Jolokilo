// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:sqflite/sqlite_api.dart';

import '../../domain/body/body_measure.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../platform/backup/backup_place.dart';
import '../../platform/backup/key_store.dart';
import '../columns.dart';
import '../database.dart';
import '../database_files.dart';
import '../database_opener.dart';
import '../database_problem.dart';
import '../export/export_file.dart';
import '../layout.dart';
import '../new_id.dart';
import '../patience.dart';
import '../tables.dart';
import 'backup_file.dart';
import 'backup_lock.dart';
import 'backup_password.dart';
import 'content.dart';
import 'rebuild.dart';

export 'backup_file.dart' show BackupState;
export 'backup_lock.dart' show BackupKey;
export 'backup_password.dart' show BackupPassword, BackupPasswordState;
export 'content.dart' show BackupContent;

/// Why a backup failed, as stored in `backup_run`. A stored name never
/// changes.
enum BackupFailure {
  placeFull('place_full'),

  /// The user has to choose the place again.
  placeGone('place_gone'),
  placeFailed('place_failed'),

  /// It can't be reached now, which is normal for one in the internet. Nobody
  /// has to do anything.
  placeOffline('place_offline'),

  /// The user has to allow the app at its files there, see
  /// [PlaceProblem.refused].
  placeRefused('place_refused'),

  /// The folder there is gone, see [PlaceProblem.missing]: the user has to say
  /// where the backups go from now on.
  placeMissing('place_missing'),

  /// See [PlaceProblem.noFolder].
  placeNoFolder('place_no_folder'),

  /// See [PlaceProblem.readOnly].
  placeReadOnly('place_read_only'),

  /// What came back from the place is not what was written.
  notAsWritten('not_as_written'),
  phoneFull('phone_full'),

  /// The app's own database can't be read completely.
  databaseDamaged('database_damaged'),

  /// There is a password, but this phone can't use its key any more: the user
  /// has to enter one again. Nothing is backed up without it meanwhile.
  passwordGone('password_gone'),
  failed('failed');

  const BackupFailure(this.stored);
  final String stored;

  /// Null if the backup worked.
  static BackupFailure? of(BackupRun run) => switch (run.failure) {
    null => null,
    final name => values.firstWhere(
      (it) => it.stored == name,
      orElse: () => failed,
    ),
  };
}

/// A backup at a place, as the list shows it.
final class FoundBackup {
  const FoundBackup({
    required this.name,
    required this.bytes,
    required this.state,
    this.made,
    this.plans,
    this.workouts,
    this.series,
    this.isUnread = false,
    this._number = 0,
  });

  final String name;
  final int bytes;

  /// Null if the place did not give the file just now: nobody knows. Also if
  /// [isUnread].
  final BackupState? state;

  /// As the file says; null if it doesn't.
  final Moment? made;
  final int? plans;
  final int? workouts;

  /// Of the database it was made from, see [Backups.ownSeries]. Only how it
  /// begins if [isUnread].
  final String? series;

  /// From [Backups.glance]: only its name and size are known, and
  /// [Backups.prepare] says whether it is good.
  final bool isUnread;
  final int _number;
}

/// A copy of what was on the phone before a backup was restored.
final class EarlierState {
  const EarlierState._(
    this._file,
    this.made,
    this.plans,
    this.workouts,
    this.weights,
  );

  final File _file;
  final DateTime made;

  /// Null if the copy can't be read.
  final int? plans;
  final int? workouts;
  final int? weights;
}

enum RestoreProblemKind {
  /// The user has to choose the place again.
  placeGone,
  placeFailed,

  /// It can't be reached now.
  placeOffline,

  /// See [PlaceProblem.refused].
  placeRefused,

  /// See [PlaceProblem.missing].
  placeMissing,
  noSuchBackup,

  /// Cut off, changed, or no backup at all.
  damaged,

  /// The app has to be updated first.
  newer,

  /// It is locked, and this phone does not have its key.
  passwordNeeded,

  /// Or somebody changed the file on purpose: nobody can tell one from the
  /// other.
  passwordWrong,

  /// It would be lost: it has to be finished first.
  workoutRunning,
  phoneFull,

  /// Anything else. Trying again later can help.
  failed,
}

/// Nothing on the phone was changed.
final class RestoreProblem implements Exception {
  const RestoreProblem(this.kind, [this.cause]);

  final RestoreProblemKind kind;

  /// Neither shown nor logged, it can hold what the user stored.
  final Object? cause;

  @override
  String toString() => 'Restore problem: ${kind.name}';
}

/// A backup that was checked completely and only waits for the user's yes.
final class ReadyRestore {
  const ReadyRestore._(
    this._folder, {
    required this._key,
    required this.made,
    required this.plans,
    required this.workouts,
    required this.weights,
  });

  final Directory _folder;

  /// What opened it, if it was locked.
  final BackupKey? _key;
  final Moment made;

  /// Counted in the data itself.
  final int plans;
  final int workouts;
  final int weights;
}

/// Makes backups at a [BackupPlace], looks at them and restores them.
///
///     final backups = Backups(factory: databaseFactory,
///         folder: await getDatabasesPath(), database: services.database,
///         password: const BackupPassword(store: PhoneKeyStore()));
///
///     // After a workout. Never throws, and the app goes on meanwhile.
///     final run = await backups.backUp(place, placeName: 'folder');
///     final why = BackupFailure.of(run); // null: it worked
///
///     // Restoring: list, check, ask the user, replace, open again.
///     final found = await backups.list(place);
///     final ready = await backups.prepare(place, found.first.name);
///     try {
///       await backups.restore(ready);
///     } finally {
///       // The old database is closed in any case: open it as at the start.
///     }
///
/// One thing at a time: a call waits until the one before it is done.
///
/// **Which backups go.** Each database has a random series, and its backups
/// count up in it. Only good ones of the same series make room, never by the
/// clock. A new or restored database starts a new series. So an empty app can
/// never push out the backups of what was lost, nor one phone those of
/// another.
final class Backups {
  /// Without a [database] only looking and restoring work: for the page that
  /// says that the database can't be opened. What is there then is kept, see
  /// [DatabaseFiles.damaged].
  Backups({
    required this._factory,
    required String folder,
    required JolokiloDatabase? database,
    required this._password,
    this._layout = jolokiloLayout,
    this._now = Moment.now,
    this._onProblem,
    this._answerWithin = const Duration(minutes: 2),
  }) : _inUse = database,
       _opener = DatabaseOpener(
         _factory,
         folder,
         layout: _layout,
         inUse: database,
       ),
       _work = Directory('$folder/backup'),
       _earlier = DatabaseFiles(
         folder,
         copies: 'copies-before-restore',
         // All of the last ten backups can be tried one after the other, and
         // the way back to what was there before the first one still exists.
         kept: 12,
       );

  /// How many good backups of a series stay.
  static const kept = 10;

  /// How many backups stay that could not be read back, so that nobody knows
  /// whether they are good. Without a limit a place that can be written but
  /// not read would fill up.
  static const keptUnchecked = 3;

  /// The setting that holds the series, the last number, and the names of the
  /// backups that were never read back.
  static const seriesSetting = 'backup_series';

  /// True if the backups have a password. That a key is stored says the same;
  /// this one is still there when the key is gone.
  static const passwordSetting = 'backup_password';

  /// The day on which the user last put off entering a lost password again.
  static const passwordPutOffSetting = 'backup_password_put_off';

  /// Settings that say something about this phone, not about the training: a
  /// restored database keeps what they say here. The questions for permissions
  /// would otherwise never be asked on a new phone.
  static const settingsOfPhone = [
    'asked_for_rest_signal',
    'asked_for_exact_rest',
    // Whether and where this phone makes backups, see `BackupJob`.
    'backup',
    passwordSetting,
    passwordPutOffSetting,
  ];

  final DatabaseFactory _factory;
  final JolokiloDatabase? _inUse;
  final BackupPassword _password;
  final Layout _layout;
  final Moment Function() _now;

  /// Hears why a backup failed, or why older ones could not be deleted; for
  /// the console only, since it can name what the user stored.
  final void Function(Object error, StackTrace trace)? _onProblem;

  /// How long a place on the phone may take for each step, and more for a big
  /// file. A [DistantPlace] says it itself.
  final Duration _answerWithin;
  final DatabaseOpener _opener;
  final Directory _work;
  final DatabaseFiles _earlier;

  JolokiloDatabase get _database =>
      _inUse ?? (throw StateError('Without a database'));

  // The password

  /// The password as it counts, out of what was [typed]: see
  /// [BackupPassword.prepare].
  Future<String> preparePassword(String typed) => _password.prepare(typed);

  // Two things say that there is a password: the key on the phone and
  // [passwordSetting] in the database. They can't change in one step, so:
  // - as long as one of them says so, no backup goes out without it;
  // - the setting comes first and goes first. If the app is killed in between,
  //   either the password is asked for again or it is still on;
  // - if the second step fails, the first one is taken back.

  /// Whether there is a password, and which key goes with it. With [repair] the
  /// setting is written if only the key is there: after a kill in between, or
  /// when an older copy of the database took over.
  Future<PasswordInForce> passwordState({bool repair = false}) =>
      _passwordInTurn(() async {
        final BackupKey? key;
        try {
          key = await _keyNow();
        } on BackupPasswordGone {
          return (state: BackupPasswordState.gone, salt: null);
        }
        if (key == null) return (state: BackupPasswordState.off, salt: null);
        if (repair && !await _isPasswordNoted()) await _notePassword(true);
        return (state: BackupPasswordState.on, salt: key.recipe.salt);
      });

  /// All backups from now on get the password that [preparePassword] gave. One
  /// that is being made keeps the one it began with, and those that exist stay
  /// as they are. If it throws, everything is as it was, or, if not even that
  /// could be stored, the password is [BackupPasswordState.gone].
  Future<PasswordInForce> setPassword(String prepared) async =>
      usePassword(await _password.make(prepared));

  /// The same with the key of a backup that was opened, see [restore].
  Future<PasswordInForce> usePassword(BackupKey key) =>
      _passwordInTurn(() async {
        final wasNoted = await _isPasswordNoted();
        final before = await _password.stored();
        await _notePassword(true);
        try {
          await _password.keep(key);
        } catch (_) {
          // Not if the key of before is lost now: then it has to be asked for.
          if (!wasNoted && before.isSame(await _password.stored())) {
            await _noteAgain(false);
          }
          rethrow;
        }
        return (state: BackupPasswordState.on, salt: key.recipe.salt);
      });

  /// All backups from now on have none. If it throws, it is still on.
  Future<PasswordInForce> removePassword() => _passwordInTurn(() async {
    final wasNoted = await _isPasswordNoted();
    await _notePassword(false);
    try {
      await _password.remove();
    } catch (_) {
      if (wasNoted) await _noteAgain(true);
      rethrow;
    }
    return (state: BackupPasswordState.off, salt: null);
  });

  Future<bool> _isPasswordNoted() async =>
      await _inUse?.read.setting(passwordSetting) == true;

  Future<void> _notePassword(bool isOn) => _database.write((writer) async {
    await writer.setSetting(passwordSetting, isOn ? true : null);
    // If it is ever lost again, that is said at once.
    await writer.setSetting(passwordPutOffSetting, null);
  });

  /// After something failed already, and that is what the caller has to hear.
  Future<void> _noteAgain(bool isOn) async {
    try {
      await _notePassword(isOn);
    } catch (error, trace) {
      _onProblem?.call(error, trace);
    }
  }

  /// Not in the turn of the backups: nobody should wait for one that runs.
  Future<R> _passwordInTurn<R>(Future<R> Function() action) =>
      _inTurn(action, of: 'password');

  /// Null without a password. Throws a [BackupPasswordGone] if there is one, but
  /// not its key: never does a backup go out without it by itself.
  Future<BackupKey?> _key() => _passwordInTurn(_keyNow);

  Future<BackupKey?> _keyNow() async {
    final key = await _password.key();
    if (key == null && await _isPasswordNoted()) {
      throw const BackupPasswordGone();
    }
    return key;
  }

  // Making one

  // On Android a statement that meets a damaged page deletes the whole database,
  // on every connection that can write. So here:
  // - what only reads goes over [JolokiloDatabase.readBeside], which can't;
  // - before the connection in use does anything, all pages were read that way
  //   and a checked copy lies beside the database, [DatabaseFiles.beforeBackup].
  //   Without room for it there is no backup, only the note that it failed;
  // - the copy goes only after all pages were read once more. If it stays and
  //   the database is gone, the next start offers it.

  /// Makes a backup of everything, puts it at [place], reads it back, and only
  /// then deletes good older ones beyond [kept]. Returns what is stored about
  /// it, also if it failed; never throws. In a damaged database nothing is
  /// stored any more. [placeName] is stored: a short name of the kind of
  /// place, such as `folder`. [onGood] hears what a good one holds, its name at
  /// the place, and which key it needs, see [passwordState].
  ///
  /// It holds what was there when it began. The app can store something
  /// meanwhile and does not wait for it.
  ///
  /// A [DistantPlace] that can't be reached is normal: that shows before the
  /// work begins, and several times in a row are stored as one.
  Future<BackupRun> backUp(
    BackupPlace place, {
    required String placeName,
    void Function(BackupContent content, String name, String? salt)? onGood,
  }) => _inTurn(() async {
    final answering = _AnsweringPlace(place, _answerWithin);
    BackupFailure? failure;
    // What the place reads or writes too late must not hit the next one.
    final all = _making;
    final folder = Directory('${all.path}/${newId()}');
    var isWhole = false;
    var checked = <String>{};
    Map<String, _Seen>? seen;
    try {
      await _opener.check(_who);
      isWhole = true;
      final key = await _key();
      final there = place is DistantPlace ? await answering.list() : null;
      await _makeEmpty(all);
      await folder.create();
      final when = _now();
      final copy = await _makeCopyBefore(folder);
      final made = await _make(copy, when, folder, answering, key, there);
      final name = await _put(made, folder, answering);
      checked = {name};
      onGood?.call(copy.content, name, key?.recipe.salt);
      if (answering.mark.isNotEmpty) {
        seen = {
          ...made.seen,
          name: (
            bytes: await made.file.length(),
            isGood: true,
            lock: _idOf(key?.recipe),
            isOurs: true,
          ),
        };
      }
      checked.addAll(await _dropOlder(made, folder, answering, seen));
    } catch (error, trace) {
      _onProblem?.call(error, trace);
      failure = _failureOf(error);
    }
    await _tidy(all);

    BackupRun run() => BackupRun(
      id: newId(),
      place: placeName,
      when: _now(),
      failure: failure?.stored,
    );
    final result = run();
    if (!isWhole) return result;
    try {
      if (failure == BackupFailure.placeOffline &&
          (await lastRun(place: placeName))?.failure == failure!.stored) {
        return result;
      }
      if (failure == BackupFailure.databaseDamaged) {
        await _opener.check(_who);
      }
      await _database.write((writer) async {
        await writer.add(BackupRuns.table, result);
        if (checked.isEmpty) return;
        final numbers = _Numbers.of(await writer.setting(seriesSetting));
        await writer.setSetting(
          seriesSetting,
          numbers.without(checked, seen, answering.mark).toJson(),
        );
      });
    } catch (_) {
      // Damaged, no room or already closed. The backup is what it is.
    }
    try {
      await _opener.check(_who);
      await _opener.files.deleteBeforeBackup();
    } on DatabaseProblem catch (error, trace) {
      // The copy stays.
      _onProblem?.call(error, trace);
      if (error.kind == DatabaseProblemKind.damaged) {
        failure = BackupFailure.databaseDamaged;
        return run();
      }
    } on FileSystemException {
      // One copy too many does no harm; the next backup deletes it.
    }
    return result;
  });

  /// Exists only while a backup is made.
  late final _making = Directory('${_work.path}/making');

  /// Whether the last backup never got to its end, because the app was closed.
  /// Only before the first one is made: after that it can be the one that runs.
  bool get wasCutOff => _making.existsSync();

  /// Whether there is a backup with this [name] at the [place]. False if the
  /// place does not say.
  Future<bool> has(BackupPlace place, String name) => _inTurn(() async {
    try {
      final there = await _AnsweringPlace(place, _answerWithin).list();
      return there.any((it) => it.name == name);
    } on PlaceException {
      return false;
    } on _NoAnswer {
      return false;
    }
  });

  /// What is on the phone now, to compare. It can be asked while a backup is
  /// made, and it does no harm to a damaged database.
  Future<BackupContent> content() => _database.readBeside(readContent);

  /// Which backups in a list come from this database. Those of another phone
  /// don't, and neither do those from before a backup was restored. Null if
  /// there is none yet.
  Future<String?> ownSeries() async =>
      switch (await _inUse?.read.setting(seriesSetting)) {
        {'series': final String series} => series,
        _ => null,
      };

  /// Keeps the copies for looking apart from those of others.
  static const _who = 'backup';

  static BackupFailure _failureOf(Object error) => switch (error) {
    PlaceException(:final problem) => switch (problem) {
      PlaceProblem.full => BackupFailure.placeFull,
      PlaceProblem.gone => BackupFailure.placeGone,
      PlaceProblem.noSuchFile => BackupFailure.notAsWritten,
      PlaceProblem.offline => BackupFailure.placeOffline,
      PlaceProblem.refused => BackupFailure.placeRefused,
      PlaceProblem.missing => BackupFailure.placeMissing,
      PlaceProblem.noFolder => BackupFailure.placeNoFolder,
      PlaceProblem.readOnly => BackupFailure.placeReadOnly,
      PlaceProblem.failed => BackupFailure.placeFailed,
    },
    _NoAnswer() => BackupFailure.placeFailed,
    _NotAsWritten() => BackupFailure.notAsWritten,
    BackupPasswordGone() => BackupFailure.passwordGone,
    DatabaseProblem(kind: DatabaseProblemKind.phoneFull) =>
      BackupFailure.phoneFull,
    DatabaseProblem(kind: DatabaseProblemKind.damaged) =>
      BackupFailure.databaseDamaged,
    _ when isPhoneFull(error) => BackupFailure.phoneFull,
    _ => BackupFailure.failed,
  };

  /// Copies the database into [folder] and checks the copy: all of it is in one
  /// file and can be read. [take] is called with what does the copying.
  ///
  /// [isLocked] if [take] does that inside a transaction. On Android it locks
  /// everybody else out, readers too (`SQLiteSession` makes `BEGIN EXCLUSIVE`
  /// out of every `BEGIN`), so no other connection can count the rows. But
  /// nobody can write either: then the copy has to be the same byte for byte.
  Future<_Copy> _copy(
    Directory folder,
    Future<void> Function(Future<void> Function() copying) take, {
    required bool isLocked,
  }) async {
    await _makeEmpty(folder);
    final copy = DatabaseOpener(_factory, folder.path, layout: _layout);
    final files = _opener.files;
    try {
      String? rows;
      await take(() async {
        if (!isLocked) rows = await _database.readBeside(_countRows);
        final copied = await files.copyForLooking(_who);
        // Not locked, the caller compares them.
        if (isLocked &&
            !await DatabaseFiles.sameBytes(files.database, copied)) {
          throw StateError('Changed although it is locked');
        }
      });
      final copied = files.fileForLooking(_who).path;
      for (final suffix in ['-journal', '-wal', '']) {
        final part = File('$copied$suffix');
        if (part.existsSync()) {
          await part.rename('${copy.files.database.path}$suffix');
        }
      }
      final database = await copy.open();
      final ExportCounts counts;
      final BackupContent content;
      try {
        if (rows != null && await _countRows(database.read) != rows) {
          throw StateError('The copy holds something else');
        }
        counts = await countForExport(database.read);
        // Here nothing can change meanwhile.
        content = await readContent(database.read);
        await _intoOneFile(database);
      } finally {
        await database.close();
      }
      if (!copy.files.isInOnePiece) throw StateError('Not in one piece');
      await DatabaseFiles.deleteNotes(copy.files.database);
      return (file: copy.files.database, counts: counts, content: content);
    } finally {
      await files.deleteLooking(_who);
    }
  }

  /// Makes [DatabaseFiles.beforeBackup], which is also what goes into the
  /// backup. An earlier one is replaced only by a good one.
  Future<_Copy> _makeCopyBefore(Directory folder) async {
    final files = _opener.files;
    _Copy? copy;
    for (var attempt = 1; copy == null; attempt++) {
      try {
        copy = await _copy(folder, (copying) async {
          // Not even a lock is taken: that would be a statement already, and
          // whoever logs a set would wait until a slow phone has copied all.
          await copying();
          final copied = files.fileForLooking(_who);
          if (!await DatabaseFiles.sameBytes(files.database, copied)) {
            throw StateError('Somebody wrote meanwhile');
          }
        }, isLocked: false);
      } catch (error) {
        if (isPhoneFull(error)) rethrow;
        if (attempt < 5) continue;
        // Somebody writes all the time, or it was damaged just now. If all
        // pages can be read, lock the others out: that reads only the first
        // page.
        await _opener.check(_who);
        // While this runs nobody else writes: the files are not in the middle
        // of anything, and all of it is in them. SQLite's own ways to copy are
        // newer than Android 7. Closing a file makes SQLite's lock on it
        // invisible for other processes; that is after the copying, and the
        // app has only one.
        copy = await _copy(
          folder,
          (copying) => _database.write((_) => copying()),
          isLocked: true,
        );
      }
    }
    final (:file, :counts, :content) = copy;
    return (
      file: await file.rename(files.beforeBackup.path),
      counts: counts,
      content: content,
    );
  }

  Future<_Made> _make(
    _Copy copy,
    Moment when,
    Directory folder,
    _AnsweringPlace place,
    BackupKey? key,
    List<PlacedFile>? listed,
  ) async {
    final there = listed ?? await place.list();
    late _Numbers numbers;
    await _database.write((writer) async {
      numbers = _Numbers.of(await writer.setting(seriesSetting))
          .next(there, when, place.mark);
      await writer.setSetting(seriesSetting, numbers.toJson());
    });
    final header = BackupHeader(
      layout: _layout.version,
      made: when,
      series: numbers.series,
      number: numbers.last,
      plans: copy.counts.plans,
      workouts: copy.counts.workouts,
      databaseBytes:
          await copy.file.length() + (key == null ? 0 : lockTagBytes),
      lock: key == null
          ? null
          : (recipe: key.recipe, nonce: DatabaseLock.newNonce()),
    );
    final file = File('${folder.path}/backup');
    await writeBackupFile(file, header, copy.file, key: key);
    if (await file.length() > largestBackup) {
      throw StateError('Too big to be read again');
    }
    return (
      header: header,
      file: file,
      unchecked: numbers.unchecked,
      seen: numbers.seen,
      from: copy.file,
      key: key,
    );
  }

  /// How many rows each table has, as text to compare.
  static Future<String> _countRows(Reader reader) async => [
    for (final table in [for (final it in recordTables) it.name, 'setting'])
      (await reader.sql('SELECT count(*) AS n FROM $table'))
          .single
          .columns['n'],
  ].join(' ');

  /// Puts what SQLite keeps beside the file into it, and keeps it so.
  static Future<void> _intoOneFile(JolokiloDatabase database) =>
      database.read.sql('PRAGMA journal_mode = DELETE');

  /// Returns the name of the backup, which is good.
  Future<String> _put(
    _Made made,
    Directory folder,
    _AnsweringPlace place,
  ) async {
    final (:header, :file, :unchecked, seen: _, :from, :key) = made;
    final name = _nameOf(header.made, header.series, header.number);
    final back = File('${folder.path}/back');
    try {
      await place.write(name, file);
      await place.read(name, back, await file.length());
    } catch (_) {
      // If the file is there, it may well be good: it stays, but not any
      // number of them.
      await _dropUnchecked(unchecked, place);
      rethrow;
    }
    final check = await checkBackupFile(back, newestLayout: _layout.version);
    // A locked one is opened once, so that nobody finds out only on a new phone
    // that it does not open.
    if (check.state != (key == null ? BackupState.good : BackupState.locked) ||
        !await DatabaseFiles.sameBytes(file, back) ||
        key != null && !await openLockedBackup(back, key, sameAs: from)) {
      try {
        await place.delete(name);
      } on PlaceException {
        // The list will show it as damaged.
      }
      throw const _NotAsWritten();
    }
    await back.delete();
    return name;
  }

  /// Deletes only what was never known to be good. [names] has the oldest
  /// first.
  Future<void> _dropUnchecked(List<String> names, _AnsweringPlace place) async {
    final tooMany = names.length - keptUnchecked;
    if (tooMany <= 0) return;
    try {
      for (final name in names.take(tooMany)) {
        await place.delete(name);
      }
    } catch (error, trace) {
      // The next backup tries again.
      _onProblem?.call(error, trace);
    }
  }

  /// A backup too many does no harm: nothing here makes the new one fail, and
  /// whatever is not certain stays. Returns the names of those found whole.
  ///
  /// One that is locked is whole if its checksum is right; to open all of them
  /// each time would keep the phone busy. It counts as one of the ten if the
  /// key of this phone fits: it was opened when it was made. One with another
  /// password does not count, the user may have forgotten it. It goes only when
  /// there are ten newer ones that count.
  ///
  /// With [seen], for a [DistantPlace], a file is read only once: what was
  /// found then counts as long as the list has the file with that name and
  /// size. That does not make a good backup go for a bad one: the newest was
  /// read back whole a moment ago, and each of the others when it was made. A
  /// server could spoil one since without changing its size, but then it could
  /// also answer well today and spoil it tomorrow. What was found elsewhere is
  /// not in [seen]: somebody may have copied the files to another server, and
  /// not all of them well, see [DistantPlace.mark]. [seen] is brought up to date
  /// here.
  ///
  /// At a [DistantPlace] only files go that this app put there itself since the
  /// user signed in, also if it never heard that one had arrived. There the user
  /// can have a collection of backups, copied by hand, and nobody could tell
  /// them from ours. After signing in again a few too many stay.
  Future<Set<String>> _dropOlder(
    _Made made,
    Directory folder,
    _AnsweringPlace place,
    Map<String, _Seen>? seen,
  ) async {
    final newest = made.header;
    final names = <String>{};
    try {
      final own = [
        for (final file in await place.list())
          if (_parseName(file.name) case final its?
              when newest.series.startsWith(its.series) &&
                  its.number < newest.number)
            (name: file.name, bytes: file.bytes, number: its.number),
      ]..sort((a, b) => b.number.compareTo(a.number));
      if (own.length < kept) return names;
      var good = 1; // The new one.
      final old = <String>[];
      for (final file in own) {
        // The name says nothing for sure, and a damaged file is not one of
        // the ten.
        final _Seen found;
        if (seen?[file.name] case final before?
            when before.bytes == file.bytes) {
          found = before;
        } else {
          final check = await _look(place, file.name, file.bytes, folder);
          if (check == null) continue;
          final header = check.header;
          found = (
            bytes: file.bytes,
            isGood:
                (check.state == BackupState.good ||
                    check.state == BackupState.locked) &&
                header!.series == newest.series &&
                header.number == file.number,
            lock: _idOf(header?.lock?.recipe),
            // Its upload arrived, but the app ended or lost the connection
            // before it was noted. Nobody else ever gives a file this series
            // and number, and the file says both itself.
            isOurs: made.unchecked.contains(file.name),
          );
          seen?[file.name] = found;
        }
        if (!found.isGood) continue;
        names.add(file.name);
        if (good < kept) {
          if (found.lock == null || found.lock == _idOf(made.key?.recipe)) {
            good++;
          }
        } else if (seen == null || found.isOurs) {
          old.add(file.name);
        }
      }
      // The oldest first, in case this is cut off.
      for (final name in old.reversed) {
        await place.delete(name);
        seen?.remove(name);
      }
    } catch (error, trace) {
      // The next backup tries again.
      _onProblem?.call(error, trace);
    }
    return names;
  }

  // Names: jolokilo-2026-12-29-18.05-1a2b3c4d-12.jolokilo. The day and time
  // are for people; only the end is read, and never believed without a look
  // into the file.

  static String _nameOf(Moment made, String series, int number) {
    final local = made.utc
        .add(Duration(minutes: made.offsetMinutes))
        .toIso8601String();
    return 'jolokilo-${local.substring(0, 10)}-${local.substring(11, 13)}.'
        '${local.substring(14, 16)}-${series.substring(0, 8)}-'
        '$number$backupEnding';
  }

  static ({String series, int number})? _parseName(String name) =>
      switch (backupName.firstMatch(name)) {
        null => null,
        final match => (series: match[1]!, number: int.parse(match[2]!)),
      };

  // Looking

  /// A file the app has not finished writing, `BackupFolder` calls it so, is
  /// no backup.
  static bool _isOurs(String name) {
    final small = name.toLowerCase();
    return small.contains(backupEnding) && !small.endsWith('.part');
  }

  /// How many backups there are by their names, without looking into them.
  Future<int> count(BackupPlace place) => _inTurn(() async {
    try {
      return (await _AnsweringPlace(
        place,
        _answerWithin,
      ).list()).where((it) => _isOurs(it.name)).length;
    } on _NoAnswer {
      throw const PlaceException(PlaceProblem.failed, 'No answer');
    }
  });

  /// What is on the phone now, counted as in the backups.
  Future<({int plans, int workouts, int weights})> contentHere() =>
      _database.readTogetherBeside((reader) async {
        final counts = await countForExport(reader);
        return (
          plans: counts.plans,
          workouts: counts.workouts,
          weights: await _weights(reader),
        );
      });

  static Future<int> _weights(Reader reader) async =>
      (await reader.sql(_weightsSql, [
            BodyMeasure.weight.id,
          ])).single.columns['n']!
          as int;
  static const _weightsSql =
      'SELECT count(*) AS n FROM measurement '
      'WHERE body_part_id = ? AND deleted_utc_ms IS NULL';

  /// The backups at the place, the newest first, those without a time last. Each
  /// file is read whole. Damaged ones are in the list too. A locked one is
  /// good if the key of this phone fits. Files without our
  /// ending are left out unread. Throws a [PlaceException] if the place itself
  /// is the problem.
  Future<List<FoundBackup>> list(BackupPlace at) => _inTurn(() async {
    final place = _AnsweringPlace(at, _answerWithin);
    final folder = Directory('${_work.path}/looking');
    try {
      final own = await _ownKey();
      final found = <FoundBackup>[];
      for (final file in await place.list()) {
        if (!_isOurs(file.name)) continue;
        BackupCheck? check;
        try {
          await _makeEmpty(folder);
          check = await _look(place, file.name, file.bytes, folder);
        } on FileSystemException {
          // The phone, not the backup.
        }
        found.add(
          FoundBackup(
            name: file.name,
            bytes: file.bytes,
            state: switch (check) {
              (state: BackupState.locked, header: BackupHeader(:final lock?))
                  when lock.recipe == own?.recipe =>
                BackupState.good,
              _ => check?.state,
            },
            made: check?.header?.made,
            plans: check?.header?.plans,
            workouts: check?.header?.workouts,
            series: check?.header?.series,
            number: check?.header?.number ?? 0,
          ),
        );
      }
      return found..sort(_newestFirst);
    } on _NoAnswer {
      throw const PlaceException(PlaceProblem.failed, 'No answer');
    } finally {
      await _tidy(folder);
    }
  });

  static int _newestFirst(FoundBackup a, FoundBackup b) {
    int time(FoundBackup it) => it.made?.utc.millisecondsSinceEpoch ?? -1;
    final byTime = time(b).compareTo(time(a));
    if (byTime != 0) return byTime;
    final byNumber = b._number.compareTo(a._number);
    return byNumber != 0 ? byNumber : a.name.compareTo(b.name);
  }

  /// The same for a [DistantPlace], where reading all of them would be ten
  /// downloads before anybody has picked one. Only the names and sizes are
  /// asked for, and a name proves nothing: [prepare] reads the whole file and
  /// checks it before anything is replaced.
  Future<List<FoundBackup>> glance(DistantPlace at) => _inTurn(() async {
    try {
      return [
        for (final file in await _AnsweringPlace(at, _answerWithin).list())
          if (_isOurs(file.name)) _glanceAt(file),
      ]..sort(_newestFirst);
    } on _NoAnswer {
      throw const PlaceException(PlaceProblem.failed, 'No answer');
    }
  });

  static FoundBackup _glanceAt(PlacedFile file) {
    final its = _parseName(file.name);
    return FoundBackup(
      name: file.name,
      bytes: file.bytes,
      state: null,
      isUnread: true,
      made: its == null ? null : _timeIn(file.name),
      series: its?.series,
      number: its?.number ?? 0,
    );
  }

  /// The same for a name alone. Null if it is not one that this app gives.
  static Moment? timeOf(String name) =>
      _parseName(name) == null ? null : _timeIn(name);

  /// By the clock of the phone that made it, which the name does not say: so
  /// only for the screen. Null if there is no such day or time.
  static Moment? _timeIn(String name) {
    final text = '${name.substring(9, 19)}T${name.substring(20, 25)}'
        .replaceFirst('.', ':');
    final time = DateTime.tryParse('${text}Z');
    return time == null || !time.toIso8601String().startsWith(text)
        ? null
        : Moment(time, offsetMinutes: 0);
  }

  /// The same for the same key, and for no other one.
  static String? _idOf(KeyRecipe? it) =>
      it == null ? null : '${it.salt} ${it.memoryKib} ${it.passes} ${it.lanes}';

  /// Null if the place does not give the file. Throws if it gives none at all.
  Future<BackupCheck?> _look(
    _AnsweringPlace place,
    String name,
    int bytes,
    Directory folder,
  ) async {
    if (bytes > largestBackup) {
      return (state: BackupState.damaged, header: null);
    }
    final file = File('${folder.path}/look-${newId()}');
    try {
      await place.read(name, file, bytes);
      return await checkBackupFile(file, newestLayout: _layout.version);
    } on PlaceException catch (error) {
      return switch (error.problem) {
        PlaceProblem.gone ||
        PlaceProblem.offline ||
        PlaceProblem.missing ||
        PlaceProblem.refused => throw error,
        _ => null,
      };
    } finally {
      await _delete(file);
    }
  }

  /// The last backup that was tried, to [place] if it is given.
  Future<BackupRun?> lastRun({String? place}) =>
      _lastRun([if (place != null) BackupRuns.place(place)]);

  /// The last one that worked.
  Future<BackupRun?> lastGoodRun({String? place}) => _lastRun([
    if (place != null) BackupRuns.place(place),
    BackupRuns.failure(null),
  ]);

  // In the order they were stored, whatever the clock said.
  Future<BackupRun?> _lastRun(List<Columns> where) async =>
      (await _database.read.all(
        BackupRuns.table,
        where: where,
        orderBy: 'rowid DESC',
        limit: 1,
      )).firstOrNull;

  // Restoring

  /// Gets the backup [name], checks all of it and builds a database from it
  /// beside the one in use, updated to the layout of this app. Nothing in use
  /// is touched. Throws a [RestoreProblem].
  ///
  /// The key of this phone opens what it locked. Whoever holds the phone sees
  /// the training anyway, and this way a forgotten password does no harm as
  /// long as the phone is there. For all others the [password] is needed, as
  /// [preparePassword] gave it.
  Future<ReadyRestore> prepare(
    BackupPlace from,
    String name, {
    String? password,
  }) => _preparing((folder, received) async {
    final place = _AnsweringPlace(from, _answerWithin);
    final file = (await place.list())
        .where((it) => it.name == name)
        .firstOrNull;
    if (file == null) {
      throw const PlaceException(PlaceProblem.noSuchFile);
    }
    if (file.bytes > largestBackup) {
      throw const RestoreProblem(RestoreProblemKind.damaged);
    }
    final whole = File('${folder.path}/backup');
    await place.read(name, whole, file.bytes);
    final (:state, :header) = await checkBackupFile(
      whole,
      newestLayout: _layout.version,
      databaseInto: received,
    );
    BackupKey? key;
    if (state == BackupState.locked) {
      key = await _open(whole, header!.lock!.recipe, received, password);
    }
    await whole.delete();
    if (state != BackupState.good && state != BackupState.locked) {
      throw RestoreProblem(
        state == BackupState.newer
            ? RestoreProblemKind.newer
            : RestoreProblemKind.damaged,
      );
    }
    return (made: header!.made, key: key);
  });

  /// Opens the locked file [whole] into [into] and returns what opened it.
  Future<BackupKey> _open(
    File whole,
    KeyRecipe recipe,
    File into,
    String? password,
  ) async {
    final own = await _ownKey();
    if (own != null &&
        own.recipe == recipe &&
        await openLockedBackup(whole, own, into: into)) {
      return own;
    }
    if (password == null) {
      throw const RestoreProblem(RestoreProblemKind.passwordNeeded);
    }
    final key = await BackupKey.derive(password, recipe);
    if (await openLockedBackup(whole, key, into: into)) return key;
    throw const RestoreProblem(RestoreProblemKind.passwordWrong);
  }

  /// Null also if there is one that can't be used: then the password is asked
  /// for.
  Future<BackupKey?> _ownKey() async {
    try {
      return await _password.key();
    } on BackupPasswordGone {
      return null;
    }
  }

  /// The same for a copy from before an earlier restore: the way back.
  Future<ReadyRestore> prepareEarlier(EarlierState state) =>
      _preparing((folder, received) async {
        await state._file.copy(received.path);
        return (made: Moment.here(state.made), key: null);
      });

  Future<ReadyRestore> _preparing(
    Future<({Moment made, BackupKey? key})> Function(
      Directory folder,
      File received,
    )
    get,
  ) => _inTurn(() async {
    final all = Directory('${_work.path}/restoring');
    try {
      await _refuseRunningWorkout();
      await _makeEmpty(all);
      final folder = Directory('${all.path}/${newId()}');
      final received = Directory('${folder.path}/received');
      await received.create(recursive: true);
      final file = File('${received.path}/database');
      final (:made, :key) = await get(received, file);
      final ExportCounts counts;
      final int weights;
      try {
        final database = await rebuildFrom(
          file,
          folder: folder,
          factory: _factory,
          layout: _layout,
        );
        try {
          counts = await countForExport(database.read);
          weights = await _weights(database.read);
        } finally {
          await database.close();
        }
      } catch (error) {
        throw RestoreProblem(switch (error) {
          _ when isPhoneFull(error) => RestoreProblemKind.phoneFull,
          DatabaseProblem(:final kind) => switch (kind) {
            DatabaseProblemKind.newer => RestoreProblemKind.newer,
            DatabaseProblemKind.phoneFull => RestoreProblemKind.phoneFull,
            DatabaseProblemKind.busy => RestoreProblemKind.failed,
            _ => RestoreProblemKind.damaged,
          },
          FileSystemException() => RestoreProblemKind.failed,
          DatabaseException() when isBusy(error) => RestoreProblemKind.failed,
          // Whatever the content makes SQLite or the records say.
          _ => RestoreProblemKind.damaged,
        }, error);
      }
      await received.delete(recursive: true);
      return ReadyRestore._(
        folder,
        key: key,
        made: made,
        plans: counts.plans,
        workouts: counts.workouts,
        weights: weights,
      );
    } catch (error) {
      await _tidy(all);
      throw _problemOf(error);
    }
  });

  /// Replaces everything on the phone by [ready], after a copy of what is
  /// there is on the phone ([earlierStates]). All or nothing, also if the app
  /// is killed or the phone goes off.
  ///
  /// It closes the database: after it, whether it worked or threw a
  /// [RestoreProblem], the app has to open it again as at its start. No page
  /// may use the old one meanwhile.
  ///
  /// Returns the key of the backup if it was locked, but the next ones are not:
  /// for [usePassword], if the user wants that.
  Future<BackupKey?> restore(ReadyRestore ready) => _inTurn(() async {
    try {
      await _refuseRunningWorkout();
      final (:file, :newKey, :unusedKey) = await _finish(ready);
      await _refuseRunningWorkout();
      await _inUse?.close();
      try {
        if (_inUse != null || await _canBeRead()) {
          await _opener.replaceWith(file, copies: _earlier);
        } else {
          await _opener.replaceUnreadable(file);
        }
      } catch (_) {
        // From then on the restored one counts: opening finishes the exchange,
        // or says that it can't.
        if (!_opener.files.isPuttingBack) rethrow;
      }
      if (newKey != null) {
        try {
          await _password.keep(newKey);
        } on KeyStoreProblem catch (error, trace) {
          // The restored settings say that there is a password, so the app
          // asks for it.
          _onProblem?.call(error, trace);
        }
      }
      try {
        await _earlier.dropOldCopies();
      } on FileSystemException {
        // One copy too many does no harm.
      }
      return unusedKey;
    } catch (error) {
      throw _problemOf(error);
    } finally {
      // Always, so that whoever calls has only one thing to do afterwards.
      await _inUse?.close();
      await _tidy(Directory('${_work.path}/restoring'));
    }
  });

  /// Without a database in use: perhaps it can be read after all.
  Future<bool> _canBeRead() async {
    try {
      await _opener.check(_who);
      return true;
    } on DatabaseProblem catch (problem) {
      if (problem.kind == DatabaseProblemKind.damaged) return false;
      rethrow;
    }
  }

  /// If the user says no.
  Future<void> discard(ReadyRestore ready) => _inTurn(() async {
    if (ready._folder.existsSync()) await _tidy(ready._folder.parent);
  });

  /// What says something about this phone stays as it is here.
  ///
  /// Only the password can be new. If the phone has none, those who get a locked
  /// backup back want the next ones locked too: so the password of the backup
  /// becomes that of the phone, `newKey`. Not if they back up without one here:
  /// that was their choice, and the backup's is the `unusedKey`.
  Future<({File file, BackupKey? newKey, BackupKey? unusedKey})> _finish(
    ReadyRestore ready,
  ) async {
    if (!ready._folder.existsSync()) {
      throw StateError('Used already, or another one was prepared since');
    }
    final (runs, settings) = _inUse == null
        ? (
            <BackupRun>[],
            <String, Object?>{
              for (final it in settingsOfPhone) it: null,
              ...settingsAfterLoss,
            },
          )
        : await _database.readBeside(
            (reader) async => (
              await reader.all(BackupRuns.table, orderBy: 'rowid'),
              {
                for (final it in settingsOfPhone) it: await reader.setting(it),
                seriesSetting: null,
              },
            ),
          );
    var (:state, salt: _) = await passwordState();
    final newKey = switch (state) {
      BackupPasswordState.on => null,
      BackupPasswordState.off when _isTurnedOn(settings['backup']) => null,
      _ => ready._key,
    };
    if (newKey != null) {
      state = BackupPasswordState.on;
      settings[passwordPutOffSetting] = null;
    }
    settings[passwordSetting] = state == BackupPasswordState.off ? null : true;
    final opener = DatabaseOpener(
      _factory,
      ready._folder.path,
      layout: _layout,
    );
    final database = await opener.open();
    try {
      await database.write((writer) async {
        await writer.run('DELETE FROM ${BackupRuns.table.name}');
        for (final run in runs) {
          await writer.add(BackupRuns.table, run);
        }
        for (final MapEntry(:key, :value) in settings.entries) {
          await writer.setSetting(key, value);
        }
      });
      await _intoOneFile(database);
    } finally {
      await database.close();
    }
    if (!opener.files.isInOnePiece) throw StateError('Not in one piece');
    return (
      file: opener.files.database,
      newKey: newKey,
      unusedKey: state == BackupPasswordState.off ? ready._key : null,
    );
  }

  /// `BackupJob` writes it.
  static bool _isTurnedOn(Object? setting) =>
      setting is Map<String, Object?> && setting['on'] == true;

  /// Only while a workout runs can the buttons of a notification write beside
  /// the app; and nobody wants to lose the sets of today.
  Future<void> _refuseRunningWorkout() async {
    if (_inUse == null) return;
    final running = await _database.readBeside(
      (it) => it.sql("SELECT 1 FROM workout WHERE state = 'running'"),
    );
    if (running.isNotEmpty) {
      throw const RestoreProblem(RestoreProblemKind.workoutRunning);
    }
  }

  static RestoreProblem _problemOf(Object error) => switch (error) {
    RestoreProblem() => error,
    PlaceException(:final problem) => RestoreProblem(switch (problem) {
      PlaceProblem.gone => RestoreProblemKind.placeGone,
      PlaceProblem.noSuchFile => RestoreProblemKind.noSuchBackup,
      PlaceProblem.offline => RestoreProblemKind.placeOffline,
      PlaceProblem.refused => RestoreProblemKind.placeRefused,
      PlaceProblem.missing => RestoreProblemKind.placeMissing,
      PlaceProblem.noFolder ||
      PlaceProblem.readOnly ||
      PlaceProblem.failed => RestoreProblemKind.placeFailed,
      // While reading, only the phone can be full.
      PlaceProblem.full => RestoreProblemKind.phoneFull,
    }, error),
    _NoAnswer() => RestoreProblem(RestoreProblemKind.placeFailed, error),
    DatabaseProblem(kind: DatabaseProblemKind.phoneFull) => RestoreProblem(
      RestoreProblemKind.phoneFull,
      error,
    ),
    _ when isPhoneFull(error) => RestoreProblem(
      RestoreProblemKind.phoneFull,
      error,
    ),
    _ => RestoreProblem(RestoreProblemKind.failed, error),
  };

  /// The copies made before each restore, the newest first; the last 12 stay.
  Future<List<EarlierState>> earlierStates() => _inTurn(() async {
    final states = <EarlierState>[];
    for (final file in _earlier.finishedCopies().reversed) {
      int? plans;
      int? workouts;
      int? weights;
      try {
        final database = await _factory.openDatabase(
          file.path,
          // Read-only: then Android does not delete a damaged file.
          options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
        );
        try {
          Future<int> count(String table) async =>
              (await database.rawQuery(
                    'SELECT count(*) AS n FROM $table '
                    'WHERE deleted_utc_ms IS NULL',
                  )).single['n']!
                  as int;
          final counted = await count('plan');
          workouts = await count('workout') + await count('cardio_entry');
          weights =
              (await database.rawQuery(_weightsSql, [
                    BodyMeasure.weight.id,
                  ])).single['n']!
                  as int;
          plans = counted;
        } finally {
          await database.close();
        }
      } on DatabaseException {
        // Damaged. It stays in the list and on the phone.
      }
      states.add(
        EarlierState._(file, file.lastModifiedSync(), plans, workouts, weights),
      );
    }
    return states;
  });

  // Files on the phone

  static Future<void> _makeEmpty(Directory folder) async {
    if (folder.existsSync()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
  }

  /// If it fails, the next call does it.
  static Future<void> _tidy(Directory folder) async {
    try {
      if (folder.existsSync()) await folder.delete(recursive: true);
    } on FileSystemException {
      // See above.
    }
  }

  static Future<void> _delete(File file) async {
    if (file.existsSync()) await file.delete();
  }

  /// Also between several objects: they share the files. Each kind [of] thing
  /// has turns of its own.
  Future<R> _inTurn<R>(Future<R> Function() action, {String of = ''}) async {
    final what = '${_work.path}/$of';
    final before = _turns[what];
    final mine = Completer<void>();
    _turns[what] = mine.future;
    try {
      await before;
      return await action();
    } finally {
      mine.complete();
      if (_turns[what] == mine.future) _turns.remove(what);
    }
  }

  static final _turns = <String, Future<void>>{};
}

/// `salt` is no secret and another one for each key; null without a key.
typedef PasswordInForce = ({BackupPasswordState state, String? salt});

typedef _Copy = ({File file, ExportCounts counts, BackupContent content});

typedef _Made = ({
  BackupHeader header,
  File file,
  List<String> unchecked,
  Map<String, _Seen> seen,

  /// The database that is in it, and the key it is locked with.
  File from,
  BackupKey? key,
});

/// What was found in a file at a [DistantPlace] when it was read whole. [lock]
/// says which key it needs. [isOurs] if the app has put it there itself.
typedef _Seen = ({int bytes, bool isGood, String? lock, bool isOurs});

/// What [Backups.seriesSetting] holds.
final class _Numbers {
  const _Numbers(
    this.series,
    this.last,
    this.unchecked, [
    this.seen = const {},
    this.seenAt = '',
  ]);

  /// Whatever can't be read starts a new series.
  factory _Numbers.of(Object? stored) => switch (stored) {
    {'series': final String series, 'last_number': final int last}
        when BackupHeader.isSeries(series) && last >= 0 =>
      _Numbers(
        series,
        last,
        [
          if (stored['unchecked'] case final List<Object?> names)
            for (final name in names)
              if (name is String &&
                  series.startsWith(Backups._parseName(name)?.series ?? '-'))
                name,
        ],
        _seenOf(stored['seen']),
        switch (stored['seen_at']) {
          final String mark => mark,
          _ => '',
        },
      ),
    _ => _Numbers(newId(), 0, const []),
  };

  final String series;
  final int last;

  /// Backups that were never read back, the oldest first. A new one is in here
  /// from before it is written, in case the app is killed.
  final List<String> unchecked;

  /// By the name of the file, see [Backups._dropOlder]. Empty for a place on the
  /// phone, where reading costs nothing.
  final Map<String, _Seen> seen;

  /// The [DistantPlace.mark] of the place where that was.
  final String seenAt;

  /// Whatever can't be read is not in it: then the file is read again.
  static Map<String, _Seen> _seenOf(Object? stored) => {
    if (stored is Map<String, Object?>)
      for (final MapEntry(key: name, :value) in stored.entries)
        if (value case {'bytes': final int bytes})
          if (value case {'bad': true})
            name: (bytes: bytes, isGood: false, lock: null, isOurs: false)
          else if (value['lock'] case final String? lock)
            name: (
              bytes: bytes,
              isGood: true,
              lock: lock,
              isOurs: value['ours'] == true,
            ),
  };

  /// Every number is used once, also when a backup fails or an older copy of
  /// the database took the place of the last one.
  _Numbers next(List<PlacedFile> there, Moment made, String mark) {
    var number = last;
    for (final file in there) {
      final its = Backups._parseName(file.name);
      if (its != null && series.startsWith(its.series) && its.number > number) {
        number = its.number;
      }
    }
    number++;
    final names = {for (final it in there) it.name};
    return _Numbers(
      series,
      number,
      [
        // Nor is it clear there who put one of that name there.
        if (mark == seenAt) ...unchecked.where(names.contains),
        Backups._nameOf(made, series, number),
      ],
      {
        // In another place nothing is known yet.
        if (mark.isNotEmpty && mark == seenAt)
          for (final MapEntry(:key, :value) in seen.entries)
            if (names.contains(key)) key: value,
      },
      mark,
    );
  }

  _Numbers without(
    Set<String> checked,
    Map<String, _Seen>? seen,
    String mark,
  ) => _Numbers(
    series,
    last,
    [
      for (final it in unchecked)
        if (!checked.contains(it)) it,
    ],
    seen ?? const {},
    mark,
  );

  Object toJson() => {
    'series': series,
    'last_number': last,
    if (unchecked.isNotEmpty) 'unchecked': unchecked,
    if (seenAt.isNotEmpty) 'seen_at': seenAt,
    if (seen.isNotEmpty)
      'seen': {
        for (final MapEntry(key: name, value: it) in seen.entries)
          name: {
            'bytes': it.bytes,
            'lock': ?it.lock,
            if (it.isOurs) 'ours': true,
            if (!it.isGood) 'bad': true,
          },
      },
  };
}

/// Gives up on a place that does not answer: everything else waits for its
/// turn behind it. What the place does later finds its files gone. A
/// [DistantPlace] knows better how long it needs, and that it is offline.
final class _AnsweringPlace {
  const _AnsweringPlace(this._place, this._within);

  final BackupPlace _place;
  final Duration _within;

  /// About 100 KB in a second, which is slow for any place.
  static const _perMegabyte = Duration(seconds: 10);

  /// Empty for a place on the phone, too: there nothing is remembered.
  String get mark => switch (_place) {
    final DistantPlace place => place.mark,
    _ => '',
  };

  Duration _for(int bytes) => switch (_place) {
    final DistantPlace place => place.longest(bytes),
    _ => _within + _perMegabyte * (bytes / (1 << 20)),
  };

  Future<R> _wait<R>(Future<R> answer, [int bytes = 0]) =>
      answer.timeout(_for(bytes), onTimeout: () => throw const _NoAnswer());

  Future<List<PlacedFile>> list() => _wait(_place.list());
  Future<void> write(String name, File from) async {
    final bytes = await from.length();
    return _wait(_place.write(name, from), bytes);
  }

  Future<void> read(String name, File to, int bytes) =>
      _wait(_place.read(name, to), bytes);
  Future<void> delete(String name) => _wait(_place.delete(name));
}

final class _NoAnswer implements Exception {
  const _NoAnswer();
}

final class _NotAsWritten implements Exception {
  const _NotAsWritten();
}
