// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/database_gate.dart';
import 'data/database_opener.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'IBM Plex Sans',
    ], await rootBundle.loadString('assets/fonts/LICENSE.txt'));
  });
  runApp(
    DatabaseGate(
      open: () async =>
          DatabaseOpener(databaseFactory, await getDatabasesPath()).open(),
      // The first step that shows stored data hands the database on.
      app: (database, settings) => JolokiloApp(settings: settings),
    ),
  );
}
