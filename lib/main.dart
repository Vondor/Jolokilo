// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/database_gate.dart';
import 'app/services.dart';
import 'app/stored.dart';
import 'data/backup/backups.dart';
import 'data/database.dart';
import 'data/database_opener.dart';
import 'data/exercises/exercise_list.dart';
import 'data/exercises/exercise_store.dart';
import 'platform/backup/backup_folder.dart';
import 'platform/backup/nextcloud_access.dart';
import 'platform/backup/phone_key_store.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'IBM Plex Sans',
    ], await rootBundle.loadString('assets/fonts/LICENSE.txt'));
  });
  runApp(
    DatabaseGate(
      open: _openServices,
      takeCopy: ({required insteadOfDamaged}) async =>
          (await _opener()).takeNewestCopy(insteadOfDamaged: insteadOfDamaged),
      rescue: () async =>
          (await _backups(null), const BackupFolder(), _nextcloud),
      app: (services, settings) =>
          JolokiloApp(services: services, settings: settings),
    ),
  );
}

/// It stays the same when the database is opened anew, so a sign-in goes on.
final _nextcloud = NextcloudAccess(store: const PhoneKeyStore.nextcloud());

Future<DatabaseOpener> _opener() async =>
    DatabaseOpener(databaseFactory, await getDatabasesPath());

Future<Backups> _backups(JolokiloDatabase? database) async => Backups(
  factory: databaseFactory,
  folder: await getDatabasesPath(),
  database: database,
  password: const BackupPassword(store: PhoneKeyStore()),
  onProblem: reportToConsole,
);

/// Pages get this as `context.services`. A page needs something new from here
/// only if it is a part of Android; everything else hangs on the database.
Future<AppServices> _openServices() async {
  Future<String> loadList() => rootBundle.loadString(ExerciseList.asset);
  final database = await openWithExercises(
    await _opener(),
    loadList: loadList,
    onListProblem: (error, trace) => FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: trace),
    ),
  );
  return AppServices(
    database: database,
    loadExerciseList: loadList,
    backups: await _backups(database),
    nextcloud: _nextcloud,
  );
}
