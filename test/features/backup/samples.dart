// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/backup/backup_file.dart';
import 'package:jolokilo/data/backup/backup_lock.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/backup/content.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../../data/backup/support.dart' show cheap;
import '../../support/backup.dart';
import '../home/samples.dart';

export '../../support/backup.dart';
export '../home/samples.dart' show evening, openSplit;

Moment at(int day, int hour, int minute) =>
    Moment(DateTime.utc(2026, 12, day, hour - 1, minute), offsetMinutes: 60);

/// Files that say in front what they hold, as the list shows it. What is
/// behind that can't be used.
Future<void> putFiles(
  FoldersOfTest folders,
  List<(Moment made, int workouts, int plans)> backups, {
  int? layout,
  String series = '0123456789abcdef0123456789abcdef',

  /// With a password nobody here knows.
  bool locked = false,
}) async {
  final folder = Directory.systemTemp.createTempSync('jolokilo');
  try {
    final foreign = locked
        ? await BackupKey.derive('somebody else', KeyRecipe.fresh(cheap))
        : null;
    final inside = File('${folder.path}/inside')
      ..writeAsBytesSync(List.filled(500, 7));
    for (final (index, (made, workouts, plans)) in backups.indexed) {
      final file = File('${folder.path}/$index');
      await writeBackupFile(
        file,
        BackupHeader(
          layout: layout ?? jolokiloLayout.version,
          made: made,
          series: series,
          number: backups.length - index,
          plans: plans,
          workouts: workouts,
          databaseBytes: 500 + (locked ? lockTagBytes : 0),
          lock: locked
              ? (recipe: foreign!.recipe, nonce: DatabaseLock.newNonce())
              : null,
        ),
        inside,
        key: foreign,
      );
      folders.first.files['jolokilo-$layout-$index-${series[0]}.jolokilo'] =
          file.readAsBytesSync();
    }
  } finally {
    folder.deleteSync(recursive: true);
  }
}

/// Ten of them, the newest today at 18:42.
List<(Moment, int, int)> get ten => [
  (at(29, 18, 42), 412, 17),
  (at(27, 11, 20), 411, 17),
  (at(24, 18, 42), 410, 17),
  for (var i = 1; i <= 7; i++) (at(24 - 2 * i, 18, 30), 410 - i, 16),
];

/// The backup is on, and [runs] say how it went: null in place of a failure
/// is a good one. Whatever is there is backed up if [upToDate]; if not it is
/// tried again at once.
Future<AppServices> openWithBackup(
  WidgetTester tester,
  FoldersOfTest folders, {
  List<(Moment, String?)> runs = const [],
  bool upToDate = true,

  /// `newest` if the last workout is in it, but something else is not.
  String? covers,
  Moment? waitingSince,

  /// `gone`: there was one, but this phone has no key for it.
  BackupPasswordState password = BackupPasswordState.off,

  /// Gets the clock of the app, which stands still at 18:00 on 29 December.
  void Function(Clock clock)? clock,
}) async {
  folders.picked = 'Gym copies';
  final (services, itsClock) = await openSplit(tester, backupFolder: folders);
  clock?.call(itsClock);
  String? salt;
  if (password == BackupPasswordState.on) {
    final backups = services.backup.backups!;
    await tester.runAsync(() => backups.setPassword('three green lamps'));
    salt = (await backups.passwordState()).salt;
  }
  await services.database.write((writer) async {
    if (password == BackupPasswordState.gone) {
      await writer.setSetting(Backups.passwordSetting, true);
    }
    for (final (index, (time, failure)) in runs.indexed) {
      await writer.add(
        BackupRuns.table,
        BackupRun(id: 'r$index', place: 'folder', when: time, failure: failure),
      );
    }
    final content = await readContent(writer);
    await writer.setSetting(BackupJob.setting, {
      'on': true,
      'covers': covers == 'newest'
          ? '${content.newest} 0'
          : upToDate
          ? content.text
          : 'something else',
      'covers_salt': ?salt,
      'waiting_since_utc_ms': ?waitingSince?.utc.millisecondsSinceEpoch,
    });
  });
  return services;
}

final Uint8List broken = Uint8List.fromList(List.filled(40, 1));
