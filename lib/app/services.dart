// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';

import '../data/database.dart';
import '../data/exercises/exercise_list.dart';

/// What the pages need from below. There is one of it while the app runs.
///
///     final services = context.services; // also in initState
///     final plans = await services.database.read.all(Plans.table);
///     final names = await services.exerciseList;
///
/// Something that only needs the database is made where it is used. Only what
/// has to live as long as the app, or comes from Android, gets a field here.
class AppServices {
  AppServices({required this.database, required this._loadExerciseList});

  final JolokiloDatabase database;
  final Future<String> Function() _loadExerciseList;

  /// The app's own exercises with their names. Read when first asked for, so
  /// that it does not slow down the start, and then kept.
  late final Future<ExerciseList> exerciseList = _loadExerciseList().then(
    ExerciseList.parse,
  );
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    required this.services,
    required super.child,
    super.key,
  });

  final AppServices services;

  @override
  bool updateShouldNotify(ServicesScope old) => services != old.services;
}

extension ServicesOfApp on BuildContext {
  /// Does not make the page draw again: listen to `database.changes` for that.
  AppServices get services =>
      getInheritedWidgetOfExactType<ServicesScope>()!.services;
}
