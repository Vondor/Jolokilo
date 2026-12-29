// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/database_gate.dart';
import 'data/database_opener.dart';

void main() => runApp(
  DatabaseGate(
    open: () async =>
        DatabaseOpener(databaseFactory, await getDatabasesPath()).open(),
    // The first step that shows stored data hands the database on.
    app: (database) => const JolokiloApp(),
  ),
);
