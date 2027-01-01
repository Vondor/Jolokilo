// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/backup_job.dart';
import '../../data/backup/backups.dart';
import '../../domain/model/day.dart';
import '../../domain/model/moment.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/backup/backup_place.dart';
import '../../platform/backup/nextcloud_path.dart';
import '../workout/parts/workout_texts.dart';

/// By the clock of the place where it was made.
DateTime _local(Moment moment) =>
    moment.utc.add(Duration(minutes: moment.offsetMinutes));

/// "Today, 18:42", "Sunday, 11:20", "24 Dec, 18:42": in a list or by itself.
String backupTime(BuildContext context, Moment moment, {required Moment now}) {
  const weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  final word = switch (daysSince(moment.day, today: now.day)) {
    0 => 'today',
    1 => 'yesterday',
    > 1 && < 7 => weekdays[_local(moment).weekday - 1],
    _ => 'other',
  };
  return AppLocalizations.of(context).backupWhen(
    word,
    dateOf(context, moment.day, now: now),
    Formats.time(context, _local(moment)),
  );
}

/// "24 Dec 2026, 18:42": inside a sentence that matters.
String exactTime(BuildContext context, Moment moment) =>
    '${Formats.of(context).dayAndYear(_local(moment))}, '
    '${Formats.time(context, _local(moment))}';

/// A folder in a Nextcloud for the screen: `Backups/Jolokilo`. A line may break
/// behind each slash. Of a long one the first and the last folder stay, since
/// those tell where it is and that it is ours.
String shownPath(String? path) {
  final parts = (path ?? nextcloudFolderName).split('/');
  final shown = parts.join('/').length > 40 && parts.length > 2
      ? [parts.first, '…', parts.last]
      : parts;
  return shown.map(_shownName).join('/\u200b');
}

String _shownName(String name) {
  final signs = name.characters;
  return signs.length <= 24 ? name : '${signs.take(14)}…${signs.takeLast(8)}';
}

extension BackupTexts on AppLocalizations {
  /// "412 workouts, 17 plans", and the entries of body weight if there are any.
  String backupHolds(int workouts, int plans, [int weights = 0]) => [
    backupWorkouts(workouts),
    commonPlans(plans),
    if (weights > 0) backupWeights(weights),
  ].join(', ');

  String folderNamed(String? name) =>
      name == null ? backupFolder : backupFolderNamed(name);

  /// The place of the backups as the user knows it.
  String placeNamed(BackupJob backup) => switch (backup.place) {
    BackupPlaceKind.folder => folderNamed(backup.folderName),
    BackupPlaceKind.nextcloud => nextcloudNamed(
      backup.serverName,
      backup.folderThere,
    ),
  };

  /// With its folder on a line of its own.
  String nextcloudNamed(String? server, String? folder) =>
      server == null ? cloudRow : '${cloudNamed(server)}\n${shownPath(folder)}';

  /// What is wrong with a folder that was typed.
  String whyNoPath(PathProblem problem) => switch (problem) {
    PathProblem.signs => cloudFolderSigns,
    PathProblem.tooLong => cloudFolderLong,
    PathProblem.reserved => cloudFolderReserved,
  };

  /// Why the last backup failed and what to do, also if it never got to its
  /// end.
  String whyNotBackedUp(BackupJob backup) {
    final isCloud = backup.place == BackupPlaceKind.nextcloud;
    final there = shownPath(backup.folderThere);
    return switch (backup.failure) {
      null => backupCutOff,
      BackupFailure.placeFull => isCloud ? cloudFull : backupPlaceFull,
      BackupFailure.placeGone =>
        isCloud ? cloudGone : backupPlaceGone(folderNamed(backup.folderName)),
      BackupFailure.placeOffline => cloudOffline,
      BackupFailure.placeRefused => cloudRefused,
      BackupFailure.placeMissing => cloudMissing(there),
      BackupFailure.placeNoFolder => cloudNoFolder(there),
      BackupFailure.placeReadOnly => cloudReadOnly(there),
      BackupFailure.placeFailed ||
      BackupFailure.notAsWritten => isCloud ? cloudFailed : backupPlaceFailed,
      BackupFailure.phoneFull => backupPhoneFull,
      BackupFailure.databaseDamaged => backupDamagedHere,
      BackupFailure.passwordGone => backupPasswordGone,
      BackupFailure.failed => backupFailed,
    };
  }

  /// Why the [place] can't be read and what to do. [folder] is its name, or its
  /// path in a Nextcloud.
  String whyNoList(
    PlaceProblem problem,
    BackupPlaceKind place, {
    String? folder,
  }) => switch (problem) {
    PlaceProblem.gone when place == BackupPlaceKind.nextcloud => cloudGone,
    PlaceProblem.gone => backupPlaceGone(folderNamed(folder)),
    PlaceProblem.full => backupPhoneFull,
    PlaceProblem.offline => cloudOffline,
    PlaceProblem.refused => cloudRefused,
    PlaceProblem.missing => cloudMissing(shownPath(folder)),
    PlaceProblem.noFolder => cloudNoFolder(shownPath(folder)),
    PlaceProblem.readOnly => cloudReadOnly(shownPath(folder)),
    PlaceProblem.noSuchFile || PlaceProblem.failed =>
      place == BackupPlaceKind.nextcloud ? cloudTrouble : backupNoList,
  };

  /// Why a backup from the [place] was not taken. Nothing on the phone was
  /// changed.
  String whyNotBack(
    RestoreProblemKind problem,
    BackupPlaceKind place, {
    String? folder,
  }) => switch (problem) {
    RestoreProblemKind.placeGone => whyNoList(PlaceProblem.gone, place),
    RestoreProblemKind.placeFailed => whyNoList(PlaceProblem.failed, place),
    RestoreProblemKind.placeOffline => cloudOffline,
    RestoreProblemKind.placeRefused => cloudRefused,
    RestoreProblemKind.placeMissing => cloudMissing(shownPath(folder)),
    RestoreProblemKind.noSuchBackup => backupIsGone,
    RestoreProblemKind.damaged => backupIsDamaged,
    RestoreProblemKind.newer => backupIsNewer,
    // Both are asked for on the page.
    RestoreProblemKind.passwordNeeded => backupPasswordAsk,
    RestoreProblemKind.passwordWrong => backupPasswordWrong,
    RestoreProblemKind.workoutRunning => backupWorkoutRuns,
    RestoreProblemKind.phoneFull => backupPhoneFull,
    RestoreProblemKind.failed => backupFailed,
  };
}
