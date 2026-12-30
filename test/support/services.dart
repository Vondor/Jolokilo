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
import 'package:jolokilo/platform/files/save_window.dart';
import 'package:jolokilo/platform/rest/rest_signal.dart';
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
    loadExerciseList: loadList,
    saveWindow: saveWindow,
    restSignal: restSignal,
    now: now,
  );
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
  Uint8List? from,
}) async {
  final folder = Directory.systemTemp.createTempSync('jolokilo');
  if (from != null) {
    openerFor(folder).files.database.writeAsBytesSync(from);
  }
  final services = (await tester.runAsync(() async {
    final services = await servicesIn(
      folder,
      factory: factory ?? databaseFactoryFfiNoIsolate,
      saveWindow: saveWindow,
      restSignal: restSignal,
      now: now,
      backupFolder: backupFolder,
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
  database: JolokiloDatabase(_NoDatabase()),
  loadExerciseList: () => throw StateError(_noServices),
  restSignal: null,
);

const _noServices = 'This test has no services: use openServices';

final class _NoDatabase implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(_noServices);
}
