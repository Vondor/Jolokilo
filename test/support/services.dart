// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/data/exercises/exercise_store.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/platform/backup/backup_folder.dart';
import 'package:jolokilo/platform/backup/nextcloud_access.dart';
import 'package:jolokilo/platform/files/save_window.dart';
import 'package:jolokilo/platform/rest/rest_signal.dart';
import 'package:jolokilo/platform/share/shared_files.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../data/backup/support.dart' show backupsOf;
import '../data/support.dart';

/// The services as `main` makes them, with a real database in [folder] that
/// has the exercises of the app.
///
/// Reads the list as a file: `rootBundle` decodes it on another thread, and
/// the made-up time of a widget test never waits for that.
///
/// Only with a [backupFolder] can the app make backups, see `backup.dart`.
Future<AppServices> servicesIn(
  Directory folder, {
  DatabaseFactory? factory,
  SaveWindow saveWindow = const SaveWindow(),
  RestSignal? restSignal,
  Moment Function() now = Moment.now,
  BackupFolder? backupFolder,
  NextcloudAccess? nextcloud,
  SharedFiles sharedFiles = const NoSharedFiles(),
}) async {
  Future<String> loadList() async =>
      File(ExerciseList.asset).readAsStringSync();
  final database = await openWithExercises(
    openerFor(folder, factory: factory),
    loadList: loadList,
    onListProblem: (error, trace) => fail('$error'),
  );
  return AppServices(
    database: database,
    backups: backupFolder == null
        ? null
        : backupsOf(folder, database, factory: factory, now: now),
    backupFolder: backupFolder ?? const BackupFolder(),
    nextcloud: nextcloud,
    loadExerciseList: loadList,
    saveWindow: saveWindow,
    restSignal: restSignal,
    sharedFiles: sharedFiles,
    now: now,
  );
}

/// No other app that gives or takes a file.
class NoSharedFiles implements SharedFiles {
  const NoSharedFiles();

  @override
  Future<bool> share(
    Uint8List content, {
    required String name,
    required String title,
  }) async => false;
  @override
  void listen(void Function()? onFile) {}
  @override
  Future<String?> waiting() async => null;
  @override
  Future<Uint8List?> read(String address, {required int most}) async => null;
  @override
  Future<bool> pick() async => false;
}

/// For pages with stored data: a new database for this test, filled by [fill].
///
///     testLooks(
///       'plans',
///       page: PlansPage.new,
///       services: (tester) => openServices(tester, fill: (writer) async {
///         await writer.add(Folders.table, folder);
///       }),
///     );
///
/// It answers without another thread, so `pumpAndSettle` is enough to wait for
/// a page that reads or writes.
///
/// With [from], a file of [storedBy], it starts with what is in there.
Future<AppServices> openServices(
  WidgetTester tester, {
  Future<void> Function(Writer writer)? fill,
  SaveWindow saveWindow = const SaveWindow(),
  RestSignal? restSignal,
  Moment Function() now = Moment.now,
  DatabaseFactory? factory,
  BackupFolder? backupFolder,
  NextcloudAccess? nextcloud,
  SharedFiles sharedFiles = const NoSharedFiles(),
  Uint8List? from,
}) async {
  final folder = Directory.systemTemp.createTempSync('jolokilo');
  if (from != null) {
    openerFor(folder).files.database.writeAsBytesSync(from);
  }
  final services = (await tester.runAsync(() async {
    final services = await servicesIn(
      folder,
      factory: factory ?? const QuickFactory(),
      saveWindow: saveWindow,
      restSignal: restSignal,
      now: now,
      backupFolder: backupFolder,
      nextcloud: nextcloud,
      sharedFiles: sharedFiles,
    );
    if (fill != null) await services.database.write(fill);
    return services;
  }))!;
  addTearDown(() async {
    await services.database.close();
    folder.deleteSync(recursive: true);
  });
  return services;
}

/// SQLite in this thread. Before it opens a file that is only read, sqflite
/// asks whether the file is there, on another thread, for which the made-up
/// time of a widget test never waits. Here it hears at once.
final class QuickFactory implements DatabaseFactory {
  const QuickFactory();

  @override
  Future<Database> openDatabase(String path, {OpenDatabaseOptions? options}) =>
      IOOverrides.runWithIOOverrides(
        () => databaseFactoryFfiNoIsolate.openDatabase(path, options: options),
        _QuickFiles(),
      );

  @override
  Future<void> deleteDatabase(String path) =>
      databaseFactoryFfiNoIsolate.deleteDatabase(path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _QuickFiles extends IOOverrides {
  @override
  File createFile(String path) => _QuickFile(super.createFile(path));
}

final class _QuickFile implements File {
  _QuickFile(this._file);
  final File _file;

  @override
  String get path => _file.path;
  @override
  Directory get parent => _file.parent;
  @override
  bool existsSync() => _file.existsSync();
  @override
  Future<bool> exists() async => existsSync();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The file of a database that [fill] filled and that is closed, for tests that
/// all start with the same: filling it again for each takes most of their time.
Future<Uint8List> storedBy(
  WidgetTester tester,
  Future<void> Function(AppServices services) fill, {
  required Moment Function() now,
}) async => (await tester.runAsync(() async {
  final folder = Directory.systemTemp.createTempSync('jolokilo');
  try {
    final services = await servicesIn(
      folder,
      factory: databaseFactoryFfiNoIsolate,
      now: now,
    );
    await fill(services);
    await services.database.close();
    final files = openerFor(folder).files;
    expect(files.isInOnePiece, isTrue);
    return files.database.readAsBytesSync();
  } finally {
    folder.deleteSync(recursive: true);
  }
}))!;

/// For pages without stored data. Whoever asks the database gets an error.
AppServices noServices() => AppServices(
  database: JolokiloDatabase(
    _NoDatabase(),
    openToRead: () => throw StateError(_noServices),
  ),
  loadExerciseList: () => throw StateError(_noServices),
  restSignal: null,
  sharedFiles: const NoSharedFiles(),
);

const _noServices = 'This test has no services: use openServices';

final class _NoDatabase implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(_noServices);
}
