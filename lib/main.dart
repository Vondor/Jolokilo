// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/database_gate.dart';
import 'data/database_opener.dart';
import 'data/exercises/exercise_list.dart';
import 'data/exercises/exercise_store.dart';

void main() => runApp(
  DatabaseGate(
    open: () async => openWithExercises(
      DatabaseOpener(databaseFactory, await getDatabasesPath()),
      loadList: () => rootBundle.loadString(ExerciseList.asset),
      onListProblem: (error, trace) => FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: trace),
      ),
    ),
    // The first step that shows stored data hands the database on.
    app: (database) => const JolokiloApp(),
  ),
);
