// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';

import '../data/backup/backups.dart';
import '../data/database.dart';
import '../data/exercises/exercise_list.dart';
import '../data/workouts/workout_service.dart';
import '../domain/model/moment.dart';
import '../domain/model/records.dart';
import '../platform/backup/backup_folder.dart';
import '../platform/backup/nextcloud_access.dart';
import '../platform/files/save_window.dart';
import '../platform/rest/rest_signal.dart';
import '../platform/share/shared_files.dart';
import 'backup_job.dart';
import 'export_job.dart';

/// What the pages need from below. There is one of it while the app runs.
///
///     final services = context.services; // also in initState
///     final plans = await services.database.read.all(Plans.table);
///     final names = await services.exerciseList;
///
/// Something that only needs the database is made where it is used. Only what
/// has to live as long as the app, or comes from Android, gets a field here.
class AppServices {
  AppServices({
    required this.database,
    required this._loadExerciseList,
    this._saveWindow = const SaveWindow(),
    this.restSignal = const RestSignal(),
    this.sharedFiles = const SharedFiles(),
    this.now = Moment.now,
    this._backups,
    this._backupFolder = const BackupFolder(),
    this._nextcloud,
  });

  final JolokiloDatabase database;
  final Future<String> Function() _loadExerciseList;
  final SaveWindow _saveWindow;
  final Backups? _backups;
  final BackupFolder _backupFolder;
  final NextcloudAccess? _nextcloud;

  /// Null in tests without Android: then there is no signal and no question.
  final RestSignal? restSignal;

  /// Plans to and from other apps.
  final SharedFiles sharedFiles;

  /// The app's own exercises with their names. Read when first asked for, so
  /// that it does not slow down the start, and then kept.
  late final Future<ExerciseList> exerciseList = _loadExerciseList().then(
    ExerciseList.parse,
  );

  /// The clock. Tests set their own.
  final Moment Function() now;

  /// The one way to change a workout.
  late final workouts = WorkoutService(database, now: now);

  /// Numbers for the next set that were typed but not saved when the app went
  /// back to the first page: for which exercise of the workout and which place.
  /// The workout page takes them when the user goes on.
  (String workoutExerciseId, int place, Effort numbers)? typedNumbers;

  /// Saving everything as a file. It goes on when its page is left.
  late final export = ExportJob(this, _saveWindow);

  /// The backup after each workout. `BackupKeeper` starts it.
  late final backup = BackupJob(
    database: database,
    now: now,
    backups: _backups,
    folder: _backupFolder,
    nextcloud: _nextcloud,
  );

  /// Set if this database was opened after getting a backup back, until the
  /// app has said so.
  RestoreNote? restoreNote;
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
