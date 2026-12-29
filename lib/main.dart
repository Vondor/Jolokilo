// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/database_gate.dart';
import 'app/services.dart';
import 'data/database_opener.dart';
import 'data/exercises/exercise_list.dart';
import 'data/exercises/exercise_store.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'IBM Plex Sans',
    ], await rootBundle.loadString('assets/fonts/LICENSE.txt'));
  });
  runApp(
    DatabaseGate(
      open: _openServices,
      takeCopy: () async => (await _opener()).takeNewestCopy(),
      app: (services, settings) =>
          JolokiloApp(services: services, settings: settings),
    ),
  );
}

Future<DatabaseOpener> _opener() async =>
    DatabaseOpener(databaseFactory, await getDatabasesPath());

/// Pages get this as `context.services`. A page needs something new from here
/// only if it is a part of Android; everything else hangs on the database.
Future<AppServices> _openServices() async {
  Future<String> loadList() => rootBundle.loadString(ExerciseList.asset);
  return AppServices(
    database: await openWithExercises(
      await _opener(),
      loadList: loadList,
      onListProblem: (error, trace) => FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: trace),
      ),
    ),
    loadExerciseList: loadList,
  );
}
