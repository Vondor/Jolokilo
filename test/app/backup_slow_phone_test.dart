// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Backups on a slow phone, with years of training, while sets are logged.
@TestOn('linux')
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/platform/backup/backup_folder.dart';

import '../data/backup/support.dart' show problems;
import '../support/backup.dart';
import '../support/services.dart';
import '../support/slow_phone.dart';

/// Far more than a set needs here, and little enough not to be noticed.
const _soon = Duration(milliseconds: 500);

void main() {
  late Directory folder;
  late FoldersOfTest folders;
  late OneThread phone;
  late AppServices services;
  late BackupJob job;
  final now = Moment(DateTime.utc(2026, 12, 1, 17), offsetMinutes: 60);

  setUp(() async {
    problems.clear();
    folder = Directory.systemTemp.createTempSync('jolokilo');
    folders = FoldersOfTest();
    phone = OneThread();
    services = await servicesIn(
      folder,
      factory: phone.factory,
      now: () => now,
      backupFolder: folders,
    );
    job = services.backup;
    await services.database.write((it) => _years(it, now));
    phone.perCall = const Duration(milliseconds: 1);
    await job.start();
  });
  tearDown(() async {
    job.stop();
    await services.database.close();
    folder.deleteSync(recursive: true);
  });

  R slowly<R>(R Function() action) =>
      withSlowFiles(action, pause: const Duration(milliseconds: 30));

  Future<void> settle() async {
    var quiet = 0;
    while (quiet < 20) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      quiet = job.isRunning ? 0 : quiet + 1;
    }
  }

  int made() => folders.first.files.length;

  /// Logs sets one after the other until [end], far quicker than anybody
  /// trains, and returns how long the slowest one took.
  Future<Duration> logSets(String workout, Future<void> end) async {
    var isOver = false;
    unawaited(end.whenComplete(() => isOver = true));
    var longest = Duration.zero;
    for (var i = 50; !isOver; i++) {
      final watch = Stopwatch()..start();
      await services.database.write(
        (it) => it.add(LoggedSets.table, _set('$workout-$i', workout, i, now)),
      );
      if (watch.elapsed > longest) longest = watch.elapsed;
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    return longest;
  }

  void expectNoWaiting() => expect(
    phone.locked,
    isEmpty,
    reason: 'the only thread waited ${phone.blocked} for a lock',
  );

  test('turning it on makes one backup, whatever is stored meanwhile and '
      'however often the app looks', () async {
    await slowly(() async {
      final chosen = job.choose(turnOn: true);
      // Android's window closes, and the app is in front again.
      unawaited(job.look());
      expect(await chosen, FolderChoice.chosen);
      for (var i = 0; i < 10; i++) {
        await services.database.write((it) => it.setSetting('look', i));
        unawaited(job.look());
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      await settle();
    });
    expect((made(), job.failure, job.isWaiting), (1, null, false));
    expectNoWaiting();
  });

  test('turned on twice, also while it runs: still one', () async {
    await slowly(() async {
      expect(await job.choose(turnOn: true), FolderChoice.chosen);
      expect(await job.choose(turnOn: true), FolderChoice.chosen);
      unawaited(job.turnOnHere());
      unawaited(job.backUp());
      await settle();
      expect((made(), job.isWaiting), (1, false));
      await job.turnOff();
      expect(await job.choose(turnOn: true), FolderChoice.chosen);
      await settle();
    });
    expect((made(), job.isOn, job.isWaiting), (1, true, false));
    expectNoWaiting();
  });

  test('saving everything as a file meanwhile: no lock holds up the thread, '
      'and a set and the backup have their turn', () async {
    await services.database.write((it) => _workout(it, 'now', now, null));
    final file = File('${folder.path}/export.json');
    final exercises = await services.exerciseList;
    await slowly(() async {
      expect(await job.choose(turnOn: true), FolderChoice.chosen);
      final writing = writeExport(
        services.database,
        file: file,
        exercises: exercises,
        language: 'en',
        now: now.utc,
      );
      for (var i = 50; i < 55; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await services.database.write(
          (it) => it.add(LoggedSets.table, _set('now-$i', 'now', i, now)),
        );
        await services.database.readTogether((it) => it.all(Folders.table));
      }
      await writing;
      await settle();
    });
    expect((made(), job.failure), (1, null), reason: '$problems');
    expect(file.lengthSync(), greaterThan(0));
    expectNoWaiting();
  });

  test('sets logged while it runs do not wait for it', () async {
    await services.database.write((it) => _workout(it, 'now', now, null));
    late Duration longest;
    await slowly(() async {
      expect(await job.choose(turnOn: true), FolderChoice.chosen);
      longest = await logSets('now', settle());
    });
    expect((made(), job.failure), (1, null), reason: '$problems');
    expect(longest, lessThan(_soon));
    expectNoWaiting();
  });

  test('a workout that ends while a backup runs gets one of its own', () async {
    await slowly(() async {
      expect(await job.choose(turnOn: true), FolderChoice.chosen);
      folders.first.before = (step, _) {
        if (step != 'write' || made() > 0) return;
        unawaited(
          services.database.write((it) => _workout(it, 'new', now, now)),
        );
      };
      await settle();
    });
    expect((made(), job.isWaiting), (2, false));
    final found = await services.backup.backups!.list(folders);
    expect([for (final it in found) it.workouts], [301, 300]);
    expectNoWaiting();
  });
}

/// As many bytes as ten years have, but fewer rows, since they take most of the
/// time here.
Future<void> _years(Writer writer, Moment now) async {
  for (var i = 0; i < 300; i++) {
    await _workout(writer, 'old$i', now, now);
  }
  await writer.setSetting('much', 'x' * 8000000);
}

Future<void> _workout(
  Writer writer,
  String id,
  Moment started,
  Moment? ended,
) async {
  await writer.add(
    Workouts.table,
    Workout(
      id: id,
      planId: null,
      folderId: null,
      planName: 'Push',
      folderName: null,
      started: started,
      ended: ended,
    ),
  );
  await writer.add(
    WorkoutExercises.table,
    WorkoutExercise(
      id: 'e$id',
      workoutId: id,
      exerciseId: null,
      exerciseName: 'Press',
      kind: ExerciseKind.weightAndReps,
      position: 0,
    ),
  );
  for (var i = 0; i < 15; i++) {
    await writer.add(LoggedSets.table, _set('s$i$id', id, i, started));
  }
}

LoggedSet _set(String id, String workout, int position, Moment when) =>
    LoggedSet(
      id: id,
      workoutExerciseId: 'e$workout',
      position: 100 + position,
      done: Effort(weightGrams: 50000, reps: 8),
      logged: when,
    );
