// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:sqflite/sqlite_api.dart';

import 'database.dart';
import 'database_files.dart';
import 'database_problem.dart';
import 'layout.dart';
import 'patience.dart';

/// What a database is told that takes the place of one that was lost. It is
/// older than what was lost: with the same series of backups, its new ones
/// would push out the better ones. And nobody knows whether the backup was on.
const settingsAfterLoss = <String, Object?>{
  'backup_series': null,
  'backup': {'on': false, 'ask': true},
};

/// The setting that says whether AI is on and what it may see, see
/// `AppSettings`.
const aiSetting = 'ai';

/// What every stored state is told that comes back, from wherever: a copy, a
/// backup, the state before a restore. It can be from a time when AI was still
/// on, so AI is off until the user turns it on again (D-055).
const settingsOfReturned = <String, Object?>{aiSetting: null};

/// Opens the database, creates it at the first start and updates its layout.
/// Whatever goes wrong, the user's data stays as it was.
final class DatabaseOpener {
  /// [folder] is where the database lies, on Android `getDatabasesPath()`.
  DatabaseOpener(
    this._factory,
    this._folder, {
    this.layout = jolokiloLayout,
    this._inUse,
  });

  final DatabaseFactory _factory;
  final String _folder;
  final Layout layout;

  /// The connection of the app, if there is one already: what looks at the
  /// file beside it does so [JolokiloDatabase.between] what that one does.
  final JolokiloDatabase? _inUse;
  late final files = DatabaseFiles(
    _folder,
    beforeExchange: (file) => _tell(file, settingsOfReturned),
  );

  /// For the app itself. Throws a [DatabaseProblem].
  Future<JolokiloDatabase> open() async {
    try {
      await files.finishPuttingBack();
      final hasCopies = files.copiesToGoBackTo().isNotEmpty;
      if (!files.database.existsSync()) {
        // Not the first start: somebody or something took the file away.
        if (hasCopies) throw await _missing();
      } else {
        final found = await _look('app');
        _refuse(found);
        // Without any table, as after Android has replaced a damaged file.
        if (found.version == 0 && hasCopies) throw await _missing();
        if (found.version > 0 && found.version < layout.version) {
          await _update(found.version);
        }
      }
      return await _openForUse(mayCreate: true);
    } on DatabaseProblem catch (problem) {
      throw await _withCopy(problem);
    } catch (error) {
      throw await _withCopy(
        DatabaseProblem(switch (error) {
          _ when files.isPuttingBack => DatabaseProblemKind.updateFailed,
          _ when isPhoneFull(error) => DatabaseProblemKind.phoneFull,
          _ => _busyOrDamaged(error),
        }, error),
      );
    }
  }

  /// If the database is damaged, whether there is a copy to go back to.
  Future<DatabaseProblem> _withCopy(DatabaseProblem problem) async {
    if (problem.kind != DatabaseProblemKind.damaged) return problem;
    try {
      final copy = await _newestGoodCopy();
      return DatabaseProblem(
        problem.kind,
        problem.cause,
        copy.lastModifiedSync(),
      );
    } catch (_) {
      return problem;
    }
  }

  static DatabaseProblemKind _busyOrDamaged(Object error) =>
      error is DatabaseException && isBusy(error)
      ? DatabaseProblemKind.busy
      : DatabaseProblemKind.damaged;

  Future<DatabaseProblem> _missing() async =>
      DatabaseProblem.missing((await _newestGoodCopy()).lastModifiedSync());

  /// Throws a [DatabaseProblem] if none can be read.
  Future<File> _newestGoodCopy() async {
    Object? problem;
    for (final copy in files.copiesToGoBackTo().reversed) {
      try {
        final found = await _using(copy.path, readOnly: true, _lookAt);
        if (found.version > 0 && found.isOurs) return copy;
      } catch (error) {
        problem = error;
      }
    }
    throw DatabaseProblem(DatabaseProblemKind.damaged, problem);
  }

  /// After [DatabaseProblemKind.missing], if the user agrees: puts the newest
  /// copy that can be read in the place of the database. The copy itself
  /// stays. Does nothing if there is a database after all, except
  /// for one that says version 0: the app never got as far as finishing that
  /// one, so the copy takes its place. [open] comes next.
  ///
  /// After [DatabaseProblemKind.damaged] with [insteadOfDamaged]: whatever is
  /// there could not be opened and is kept in [DatabaseFiles.damaged].
  Future<void> takeNewestCopy({bool insteadOfDamaged = false}) async {
    try {
      await files.finishPuttingBack();
      if (!insteadOfDamaged &&
          files.database.existsSync() &&
          (await _look('app')).version > 0) {
        return;
      }
      await files.putCopyInPlace(
        await _newestGoodCopy(),
        change: (file) => _tell(file, settingsAfterLoss),
        keepOld: insteadOfDamaged,
      );
    } on DatabaseProblem {
      rethrow;
    } catch (error) {
      throw DatabaseProblem(
        isPhoneFull(error)
            ? DatabaseProblemKind.phoneFull
            : _busyOrDamaged(error),
        error,
      );
    }
  }

  /// Writes [settings] into a checked database that is not in use, whatever its
  /// version. Null removes one.
  Future<void> _tell(File file, Map<String, Object?> settings) =>
      _using(file.path, (database) async {
        // Everything ends up in the one file, and on the disk.
        await database.rawQuery('PRAGMA journal_mode = DELETE');
        await database.execute('PRAGMA synchronous = FULL');
        await database.transaction((it) async {
          for (final MapEntry(:key, :value) in settings.entries) {
            await it.delete('setting', where: 'key = ?', whereArgs: [key]);
            if (value == null) continue;
            await it.insert('setting', {
              'key': key,
              'value_json': jsonEncode(value),
            });
          }
        });
      });

  /// A second connection for a part that runs beside the app, for example the
  /// buttons of a notification. It never creates or updates the database, so
  /// that only one part of the app ever does. Close it as soon as the work is
  /// done: a connection that is left behind can keep the app from writing.
  Future<JolokiloDatabase> openBeside() async {
    if (files.isPuttingBack || !files.database.existsSync()) {
      throw const DatabaseProblem(DatabaseProblemKind.openAppFirst);
    }
    final found = await _look('beside');
    _refuse(found);
    if (found.version != layout.version) {
      throw const DatabaseProblem(DatabaseProblemKind.openAppFirst);
    }
    return _openForUse(mayCreate: false);
  }

  /// Whether all pages of the database can be read, without touching it.
  /// Throws a [DatabaseProblem] if not. It can be in use meanwhile.
  Future<void> check(String who) async {
    if (!files.database.existsSync()) {
      throw const DatabaseProblem(DatabaseProblemKind.damaged);
    }
    final found = await _look(who);
    _refuse(found);
    if (found.version != layout.version) {
      throw const DatabaseProblem(DatabaseProblemKind.damaged);
    }
  }

  void _refuse(_Found found) {
    if (found.version > layout.version) {
      throw const DatabaseProblem(DatabaseProblemKind.newer);
    }
    if (!found.isOurs) {
      throw const DatabaseProblem(DatabaseProblemKind.damaged);
    }
  }

  /// Checks the file before anything opens it for writing: when Android's
  /// SQLite finds damage in a file opened for writing, it deletes the file.
  Future<_Found> _look(String who) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await _using(files.database.path, readOnly: true, _lookAt);
      } on DatabaseException {
        // Damaged, or left in the middle of a write: then SQLite has to put
        // it in order first, which it can't do read-only. Try on a copy.
      }
      try {
        final copy = await files.copyForLooking(who);
        // Not opened directly: Android would replace a damaged copy by a new,
        // empty database without saying so, and that looks like a first start.
        // A file attached to a database in memory only gives an error.
        return await _using(inMemoryDatabasePath, (memory) async {
          await memory.execute('ATTACH DATABASE ? AS looked', [copy.path]);
          return _lookAt(memory, schema: 'looked');
        });
      } catch (error) {
        if (isPhoneFull(error)) rethrow;
        // The copy can also be bad because another part of the app was
        // writing just then.
        if (attempt == 3) {
          throw DatabaseProblem(_busyOrDamaged(error), error);
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      } finally {
        await files.deleteLooking(who);
      }
    }
  }

  Future<_Found> _lookAt(Database database, {String schema = 'main'}) async {
    final version = await _number(database, '$schema.user_version');
    // This app may not even understand the tables of a newer one.
    if (version > layout.version) return _Found(version: version, isOurs: true);
    await _checkPages(database, schema: schema);
    final application = await _number(database, '$schema.application_id');
    final tables = await _ask(
      database,
      "SELECT name FROM $schema.sqlite_master WHERE type = 'table' "
      // Android adds this one to every database.
      "AND name <> 'android_metadata'",
    );
    return _Found(
      version: version,
      // Version 0 without a table: the first start was cut off.
      isOurs: version == 0
          ? tables.isEmpty
          : application == jolokiloApplicationId,
    );
  }

  /// Puts [ready], a checked database of the layout of this app, in the place
  /// of the one there, once a copy of that one is in [copies], and leaves AI off
  /// in it. No connection
  /// may be open. If it throws, the database is what it was, unless
  /// [DatabaseFiles.isPuttingBack] says that [open] will finish the exchange.
  Future<void> replaceWith(File ready, {required DatabaseFiles copies}) async {
    await files.finishPuttingBack();
    final found = await _look('app');
    _refuse(found);
    await _copyInto(copies, found.version);
    await files.putBack(ready);
  }

  /// The same as [replaceWith] for a database that can't be opened, or is not
  /// there. Whatever is there is kept in [DatabaseFiles.damaged].
  Future<void> replaceUnreadable(File ready) async {
    await files.finishPuttingBack();
    await files.putBack(ready, keepOld: true);
  }

  /// Copies the closed database and checks the copy.
  Future<File> _copyInto(DatabaseFiles copies, int from) async {
    try {
      if (files.hasNotes) {
        // Opening and closing it for writing puts everything into one file.
        await _using(files.database.path, (it) => _number(it, 'user_version'));
      }
      // Read-only, see [_look].
      await _using(files.database.path, readOnly: true, _checkPages);
      if (!files.isInOnePiece) {
        throw FileSystemException('Still in use', files.database.path);
      }
      final copy = await copies.makeCopy(from);
      final copied = await _using(copy.path, readOnly: true, (database) async {
        await _checkPages(database);
        return _number(database, 'user_version');
      });
      await DatabaseFiles.deleteNotes(copy);
      if (copied != from) {
        throw FileSystemException('Wrong version in the copy', copy.path);
      }
      return copy;
    } catch (error) {
      throw DatabaseProblem(
        isPhoneFull(error)
            ? DatabaseProblemKind.phoneFull
            : error is DatabaseException && isBusy(error)
            ? DatabaseProblemKind.busy
            : DatabaseProblemKind.copyFailed,
        error,
      );
    }
  }

  Future<void> _update(int from) async {
    final copy = await _copyInto(files, from);
    try {
      await _using(files.database.path, _migrate);
      // On a new connection, which reads the file as it is on the disk.
      final updated = await _using(files.database.path, readOnly: true, (
        database,
      ) async {
        await _checkPages(database);
        return _number(database, 'user_version');
      });
      if (updated != layout.version) {
        throw StateError('Version $updated after the update');
      }
    } catch (error) {
      await files.undoUpdate(copy);
      throw DatabaseProblem(
        isPhoneFull(error)
            ? DatabaseProblemKind.phoneFull
            : DatabaseProblemKind.updateFailed,
        error,
      );
    }
    try {
      await files.dropOldCopies();
      await files.deleteBeforeBackup();
    } on FileSystemException {
      // One copy too many does no harm.
    }
  }

  /// Runs every missing migration in one transaction: the file has either the
  /// layout it had or the newest one, never one in between.
  Future<void> _migrate(Database database) async {
    // Rebuilding a table must not delete the rows that point to it. Can't be
    // switched inside a transaction.
    await database.execute('PRAGMA foreign_keys = OFF');
    await database.transaction((transaction) async {
      final from = await _number(transaction, 'user_version');
      // Another connection was faster.
      if (from >= layout.version) return;
      for (final migration in layout.migrations.skip(from)) {
        await migration(transaction);
      }
      final broken = await transaction.rawQuery('PRAGMA foreign_key_check');
      if (broken.isNotEmpty) {
        throw StateError('Migration leaves ${broken.length} broken links');
      }
      await transaction.execute(
        'PRAGMA application_id = $jolokiloApplicationId',
      );
      await transaction.execute('PRAGMA user_version = ${layout.version}');
    }, exclusive: true);
  }

  Future<JolokiloDatabase> _openForUse({required bool mayCreate}) async {
    // One connection for the whole app; a part beside it has its own.
    Future<Database> connect() =>
        _connect(files.database.path, singleInstance: mayCreate);

    var database = await connect();
    try {
      if (mayCreate) {
        // Android can end the app's screen but keep its process. The new
        // screen then gets the old connection, and if that was cut off inside
        // a transaction, it never answers. Closing it undoes the transaction.
        try {
          await database
              .rawQuery('PRAGMA user_version')
              .timeout(const Duration(seconds: 3));
        } on Exception {
          await database.close();
          database = await connect();
        }
      }
      await _setPatience(database);
      await patiently(() async {
        if (mayCreate && await _number(database, 'user_version') == 0) {
          await _migrate(database);
        }
        await database.execute('PRAGMA foreign_keys = ON');
        // Every stored set survives also when the phone goes off.
        await database.execute('PRAGMA synchronous = FULL');
        if (await _number(database, 'foreign_keys') != 1 ||
            await _number(database, 'user_version') != layout.version) {
          throw StateError('The database is not ready');
        }
      });
      final opened = JolokiloDatabase(
        database,
        openToRead: () => _factory.openDatabase(
          files.database.path,
          options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
        ),
      );
      await opened.noticeOutsideChanges();
      return opened;
    } catch (_) {
      await database.close();
      rethrow;
    }
  }

  Future<Database> _connect(
    String path, {
    bool readOnly = false,
    bool singleInstance = false,
  }) => patiently(
    () => _between(
      () => _factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          readOnly: readOnly,
          singleInstance: singleInstance,
        ),
      ),
    ),
  );

  Future<R> _between<R>(Future<R> Function() question) =>
      _inUse?.between(question) ?? question();

  Future<List<Map<String, Object?>>> _ask(
    DatabaseExecutor database,
    String sql,
  ) => _between(() => database.rawQuery(sql));

  /// Opens a connection of its own, and closes it whatever happens. [action]
  /// can run more than once.
  Future<R> _using<R>(
    String path,
    Future<R> Function(Database database) action, {
    bool readOnly = false,
  }) async {
    final database = await _connect(path, readOnly: readOnly);
    try {
      await _setPatience(database);
      return await patiently(() => action(database));
    } finally {
      await database.close();
    }
  }

  static Future<void> _setPatience(Database database) =>
      database.rawQuery('PRAGMA busy_timeout = ${waitInSqlite.inMilliseconds}');

  Future<void> _checkPages(
    DatabaseExecutor database, {
    String schema = 'main',
  }) async {
    final rows = await _ask(database, 'PRAGMA $schema.quick_check(1)');
    final answer = rows.firstOrNull?.values.firstOrNull;
    if (answer != 'ok') {
      throw DatabaseProblem(DatabaseProblemKind.damaged, answer);
    }
  }

  Future<int> _number(DatabaseExecutor database, String pragma) async =>
      (await _ask(database, 'PRAGMA $pragma')).single.values.single! as int;
}

final class _Found {
  const _Found({required this.version, required this.isOurs});
  final int version;
  final bool isOurs;
}
