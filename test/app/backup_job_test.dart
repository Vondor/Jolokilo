// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// When a backup is made by itself, and when the app says that something is
/// wrong: with a real database and real backups.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/platform/backup/backup_folder.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../data/backup/support.dart' show FolderKeyStore, MemoryPlace;
import '../data/support.dart';
import '../support/backup.dart';
import '../support/services.dart';

void main() {
  late Directory folder;
  late FoldersOfTest folders;
  late AppServices services;
  late BackupJob job;
  late DateTime clock;
  var ids = 0;

  Moment now() => Moment(clock, offsetMinutes: 60);

  /// As the app at its start.
  Future<void> open({bool start = true, Duration? quiet}) async {
    services = await servicesIn(
      folder,
      factory: databaseFactoryFfiNoIsolate,
      now: now,
      backupFolder: folders,
    );
    job = quiet == null
        ? services.backup
        : BackupJob(
            database: services.database,
            now: now,
            backups: services.backup.backups,
            folder: folders,
            quiet: quiet,
          );
    if (start) await job.start();
  }

  Future<void> close() async {
    job.stop();
    await services.database.close();
  }

  /// Until nothing goes on any more.
  Future<void> settle() async {
    var quiet = 0;
    for (var i = 0; i < 2000 && quiet < 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
      quiet = job.isRunning ? 0 : quiet + 1;
    }
    expect(job.isRunning, isFalse);
  }

  int made() => folders.folders.values.fold(0, (n, it) => n + it.files.length);

  Future<void> addWorkout(
    WorkoutState state, {
    String? id,
    bool withSet = true,
  }) async {
    final workout = id ?? 'w${ids++}';
    await services.database.write((writer) async {
      await writer.add(
        Workouts.table,
        Workout(
          id: workout,
          planId: null,
          folderId: null,
          planName: 'Push',
          folderName: null,
          started: now(),
          ended: state == WorkoutState.finished ? now() : null,
        ),
      );
      await writer.add(
        WorkoutExercises.table,
        WorkoutExercise(
          id: 'e$workout',
          workoutId: workout,
          exerciseId: null,
          exerciseName: 'Press',
          kind: ExerciseKind.values.first,
          position: 0,
        ),
      );
      if (!withSet) return;
      await writer.add(
        LoggedSets.table,
        LoggedSet(
          id: 's$workout',
          workoutExerciseId: 'e$workout',
          position: 1,
          done: Effort(weightGrams: 50000, reps: 8),
          logged: now(),
        ),
      );
    });
  }

  Future<String> weigh(int grams) =>
      BodyStore(services.database, now: now).addWeight(grams, when: now());

  Future<void> workout() => addWorkout(WorkoutState.finished);

  Future<void> turnOn() async {
    expect(await job.choose(turnOn: true), FolderChoice.chosen);
    await settle();
    expect(job.isOn, isTrue);
    expect(job.failure, isNull);
  }

  setUp(() async {
    clock = DateTime.utc(2026, 12, 1, 17);
    folder = Directory.systemTemp.createTempSync('jolokilo');
    folders = FoldersOfTest();
    await open();
  });
  tearDown(() async {
    await close();
    folder.deleteSync(recursive: true);
  });

  test('off until it is turned on: nothing is made or asked', () async {
    await workout();
    await settle();
    expect((job.isRead, job.isOn), (true, false));
    expect(folders.first.log, isEmpty);
    expect(folders.choices, 0);
    expect(await services.database.read.setting(BackupJob.setting), isNull);
  });

  test(
    'turning it on makes one at once, and then one after each workout',
    () async {
      await turnOn();
      expect((made(), job.count, job.folderName), (1, 1, 'Gym copies'));
      for (var i = 2; i <= 12; i++) {
        clock = clock.add(const Duration(days: 1));
        await workout();
        await settle();
        expect(made(), i > 10 ? 10 : i);
      }
      expect(job.lastGood!.when, now());
      expect((job.count, job.failure, job.daysWithout), (10, null, null));
    },
  );

  test('a body weight or a plan: soon, once for many changes, and never '
      '"backed up" before that', () async {
    await close();
    await open(quiet: const Duration(milliseconds: 150));
    await turnOn();
    expect(job.isWaiting, isFalse);
    clock = clock.add(const Duration(hours: 2));
    for (var i = 1; i <= 5; i++) {
      await weigh(80000 + i);
      await job.look();
      expect((job.isWaiting, job.isRunning, made()), (true, false, 1));
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await settle();
    expect((made(), job.isWaiting), (2, false));

    // At most once an hour, or ten backups of one evening push out the others.
    await services.database.write(
      (writer) =>
          writer.add(Folders.table, Folder(id: 'f', name: 'A', position: 0)),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await settle();
    expect((made(), job.isWaiting, job.hasFailed), (2, true, false));
    clock = clock.add(const Duration(minutes: 61));
    await job.look();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await settle();
    expect((made(), job.isWaiting), (3, false));
  });

  test('a body weight and then the app is closed: at the next start', () async {
    await turnOn();
    clock = clock.add(const Duration(hours: 9));
    await weigh(80000);
    await settle();
    expect((made(), job.isWaiting), (1, true));
    await close();
    await open();
    await settle();
    expect((made(), job.isWaiting), (2, false));
  });

  test('a change that is taken back leaves nothing waiting', () async {
    await turnOn();
    final slip = await weigh(80000);
    await settle();
    expect(job.isWaiting, isTrue);
    await services.database.write(
      (writer) => writer.erase(Measurements.table, slip),
    );
    await services.database.write(
      (writer) => writer.erase(BodyParts.table, 'weight'),
    );
    await settle();
    expect(job.isWaiting, isFalse);
    expect(
      await services.database.read.setting(BackupJob.setting),
      isNot(contains('waiting_since_utc_ms')),
    );
  });

  test('the sets of the workout that runs are not backed up yet', () async {
    await turnOn();
    await addWorkout(WorkoutState.running, id: 'empty', withSet: false);
    await settle();
    expect(job.isWaiting, isFalse, reason: 'nothing would be lost');
    await services.workouts.finish('empty');
    await addWorkout(WorkoutState.running, id: 'now');
    await settle();
    expect((job.isWaiting, made()), (true, 1));
  });

  test(
    'only after something new: not for other changes, not at each start',
    () async {
      await turnOn();
      await services.database.write(
        (writer) => writer.setSetting('look', 'dark'),
      );
      await settle();
      await job.look();
      await close();
      await open();
      await settle();
      expect(made(), 1);
    },
  );

  test('cardio counts too', () async {
    await turnOn();
    await services.database.write(
      (writer) => writer.add(
        CardioEntries.table,
        sampleRecords()[CardioEntries.table]!.first as CardioEntry,
      ),
    );
    await settle();
    expect(made(), 2);
  });

  test('not in the middle of a workout, but at its end', () async {
    await turnOn();
    folders.isThere = false;
    await workout();
    await settle();
    expect(job.failure, BackupFailure.placeGone);
    folders.isThere = true;
    await addWorkout(WorkoutState.running, id: 'now');
    clock = clock.add(const Duration(hours: 2));
    await job.look();
    await settle();
    expect(made(), 1);
    await services.database.write(
      (writer) => writer.change(Workouts.table, 'now', [Workouts.ended(now())]),
    );
    await settle();
    expect(made(), 2);
  });

  test('cut off right after the workout: made at the next start', () async {
    await turnOn();
    folders.first.silent = 'write';
    await workout();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(job.isRunning, isTrue);
    // The app is gone, and what it left behind is found by a new one. It is in
    // another folder here because in this one the old app still waits.
    await close();
    final left = folder;
    folder = Directory.systemTemp.createTempSync('jolokilo');
    Process.runSync('cp', ['-r', '${left.path}/.', folder.path]);
    left.deleteSync(recursive: true);
    folders.first.silent = null;
    expect(made(), 1);
    await open();
    await settle();
    expect(made(), 2);
    expect(job.failure, isNull);
  });

  test(
    'entered while a backup begins: it is in the file, and nothing waits',
    () async {
      await turnOn();
      clock = clock.add(const Duration(minutes: 5));
      // Before the copy is made, but after the app looked what is there: the
      // copy waits for a write that is under way, never the other way round.
      final run = job.backUp();
      await weigh(80000);
      await run;
      await settle();
      expect((made(), job.isWaiting, job.hasFailed), (2, false, false));
      final backups = services.backup.backups!;
      final newest = (await backups.list(folders)).first;
      expect((await backups.prepare(folders, newest.name)).weights, 1);
    },
  );

  test('entered once the copy is made: it waits', () async {
    await turnOn();
    clock = clock.add(const Duration(minutes: 5));
    Future<String>? entered;
    folders.first.before = (step, _) {
      if (step == 'list') entered ??= weigh(80000);
    };
    await job.backUp();
    await entered;
    await settle();
    expect((made(), job.isWaiting), (2, true));
  });

  test('what an earlier build stored about the last backup costs one more, '
      'at the first start', () async {
    await turnOn();
    await workout();
    await settle();
    expect(made(), 2);
    clock = clock.add(const Duration(hours: 9));
    final stored = await services.database.read.setting(BackupJob.setting);
    final covers = (stored! as Map<String, Object?>)['covers']! as String;
    await services.database.write(
      (it) => it.setSetting(BackupJob.setting, {
        'on': true,
        // The newest workout is the same, the checksum was another one.
        'covers': '${covers.substring(0, covers.lastIndexOf(' '))} 1a2b3c',
      }),
    );
    for (var start = 0; start < 3; start++) {
      await close();
      await open();
      await settle();
      expect((made(), job.isWaiting), (3, false));
      clock = clock.add(const Duration(hours: 9));
    }
  });

  test(
    'two workouts while one backup runs: the last state is backed up',
    () async {
      await turnOn();
      unawaited(job.backUp());
      expect(job.isRunning, isTrue);
      await workout();
      await workout();
      await settle();
      final newest = (await services.backup.backups!.list(folders)).first;
      expect(newest.workouts, 2);
    },
  );

  test('a failure: tried again after an hour, at the next workout and at the '
      'next start, not all the time', () async {
    await turnOn();
    folders.isThere = false;
    await workout();
    await settle();
    Future<int> runs() async =>
        (await services.database.read.all(BackupRuns.table)).length;
    expect(await runs(), 2);
    await job.look();
    await settle();
    expect(await runs(), 2);
    clock = clock.add(const Duration(minutes: 61));
    await job.look();
    await settle();
    expect(await runs(), 3);
    await workout();
    await settle();
    expect(await runs(), 4);
    folders.isThere = true;
    await close();
    await open();
    await settle();
    expect((await runs(), made(), job.failure), (5, 2, null));
  });

  group('the warning', () {
    test(
      'after a week of failing, with the days since the last good one',
      () async {
        await turnOn();
        clock = clock.add(const Duration(days: 3));
        folders.isThere = false;
        await workout();
        await settle();
        expect(job.daysWithout, isNull);
        clock = clock.add(const Duration(days: 6, hours: 23));
        await job.look();
        await settle();
        expect(job.daysWithout, isNull);
        clock = clock.add(const Duration(hours: 2));
        await job.look();
        await settle();
        expect(job.failure, BackupFailure.placeGone);
        expect(job.daysWithout, 10);
        // Picking the folder again helps at once.
        expect(await job.choose(turnOn: true), FolderChoice.chosen);
        await settle();
        expect((job.daysWithout, job.failure), (null, null));
      },
    );

    test('stays when the folder is picked again and it fails again, also after '
        'a restart; only a good backup ends it', () async {
      await turnOn();
      folders.first.before = (step, _) {
        if (step == 'write') throw const PlaceException(PlaceProblem.full);
      };
      await workout();
      await settle();
      clock = clock.add(const Duration(days: 10));
      await job.look();
      await settle();
      expect((job.failure, job.daysWithout), (BackupFailure.placeFull, 10));
      folders
        ..folders['Card'] = MemoryPlace()
        ..folders['Card']!.before = folders.first.before;
      for (final folder in ['Gym copies', 'Card']) {
        folders.next = folder;
        expect(await job.choose(turnOn: true), FolderChoice.chosen);
        await settle();
        expect(job.daysWithout, 10, reason: folder);
      }
      await close();
      await open();
      await settle();
      expect(job.daysWithout, 10);
      folders.folders['Card']!.before = null;
      await job.backUp();
      await settle();
      expect((job.daysWithout, job.isWaiting), (null, false));
    });

    test('a folder that never answers, and the app is always closed before '
        'that is certain', () async {
      await turnOn();
      folders.first.silent = 'write';
      await workout();
      final old = <Directory>[];
      for (final (days, warned) in [(1, null), (7, 8)]) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(job.isRunning, isTrue);
        await close();
        // Another folder, because in this one the old app still waits.
        old.add(folder);
        folder = Directory.systemTemp.createTempSync('jolokilo');
        Process.runSync('cp', ['-r', '${old.last.path}/.', folder.path]);
        clock = clock.add(Duration(days: days));
        await open();
        expect((job.daysWithout, job.failure), (warned, null));
      }
      for (final it in old) {
        it.deleteSync(recursive: true);
      }
    });

    test('not after a month without training: nothing was lost', () async {
      await turnOn();
      clock = clock.add(const Duration(days: 30));
      await job.look();
      await settle();
      expect(job.daysWithout, isNull);
      await workout();
      await settle();
      expect((made(), job.daysWithout), (2, null));
    });

    test('never before the app has tried again', () async {
      await turnOn();
      folders.isThere = false;
      await workout();
      await settle();
      await close();
      clock = clock.add(const Duration(days: 20));
      folders.isThere = true;
      await open(start: false);
      final said = <int?>[];
      job.addListener(() => said.add(job.daysWithout));
      await job.start();
      await settle();
      expect(said, isNotEmpty);
      expect(said.nonNulls, isEmpty);
      expect(made(), 2);
    });

    test('a clock that was wrong does not silence it for years', () async {
      await turnOn();
      final right = clock;
      clock = DateTime.utc(2040);
      folders.isThere = false;
      await workout();
      await settle();
      clock = right.add(const Duration(days: 1));
      await close();
      await open();
      await settle();
      expect(job.daysWithout, isNull);
      clock = clock.add(const Duration(days: 8));
      await job.look();
      await settle();
      expect(job.daysWithout, 9);
    });
  });

  group('picking the folder', () {
    test('cancelled, no window or refused: it stays off', () async {
      folders.next = null;
      expect(await job.choose(turnOn: true), FolderChoice.cancelled);
      for (final answer in [FolderChoice.noWindow, FolderChoice.failed]) {
        folders.answer = answer;
        expect(await job.choose(turnOn: true), answer);
      }
      await settle();
      expect((job.isOn, made()), (false, 0));
      expect(await services.database.read.setting(BackupJob.setting), isNull);
    });

    test('Android ends the app behind the window: a folder that was picked '
        'turns it on, none does not', () async {
      for (final picks in [false, true]) {
        final never = Completer<void>();
        folders.whileOpen = () {
          if (picks) folders.picked = 'Gym copies';
          return never.future;
        };
        unawaited(job.choose(turnOn: true));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await job.look();
        expect(job.isOn, isFalse, reason: 'still open');
        await close();
        folders.whileOpen = null;
        await open();
        await settle();
        expect((job.isOn, made()), (picks, picks ? 1 : 0));
      }
    });

    test('cancelled while Android ends the app: a folder that was picked only '
        'to get a backup back does not turn it on', () async {
      expect(await job.choose(), FolderChoice.chosen);
      final never = Completer<void>();
      folders.whileOpen = () => never.future;
      unawaited(job.choose(turnOn: true));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await close();
      folders.whileOpen = null;
      await open();
      await settle();
      expect((job.isRead, job.isOn, made()), (true, false, 0));
      expect(await services.database.read.setting(BackupJob.setting), isNull);
    });

    test('moving: the next go there, the old ones stay', () async {
      await turnOn();
      folders
        ..folders['Card'] = MemoryPlace()
        ..next = 'Card';
      expect(await job.choose(turnOn: true), FolderChoice.chosen);
      await settle();
      expect((job.folderName, job.count, made()), ('Card', 1, 2));
      folders.next = null;
      expect(await job.choose(turnOn: true), FolderChoice.cancelled);
      await workout();
      await settle();
      expect((job.isOn, job.count), (true, 2));
      expect(folders.first.files, hasLength(1));
    });

    test('only to look for a backup in another one: it stays where it is, and '
        'the other folder is given back', () async {
      await turnOn();
      folders
        ..folders['Card'] = MemoryPlace()
        ..next = 'Card';
      expect(await job.choose(), FolderChoice.chosen);
      await settle();
      expect((job.folderName, folders.picked), ('Gym copies', 'Gym copies'));
      expect(await job.folderToLook.name(), 'Card');
      await workout();
      await settle();
      expect((folders.first.files.length, job.count), (2, 2));
      expect(folders.folders['Card']!.files, isEmpty);
      await job.endVisit();
      expect((folders.picked, folders.visit.picked), ('Gym copies', null));

      // The same folder can be both.
      folders.next = 'Gym copies';
      expect(await job.choose(), FolderChoice.chosen);
      // The app ends before the page closes.
      await close();
      await open();
      await settle();
      expect((folders.picked, folders.visit.picked), ('Gym copies', null));
      expect((job.isOn, job.failure), (true, null));
    });

    test('looked into a second folder, and moved to a third one right away: '
        'Android gets the second one back', () async {
      await turnOn();
      folders
        ..folders['Card'] = MemoryPlace()
        ..folders['Stick'] = MemoryPlace()
        ..next = 'Card';
      expect(await job.choose(), FolderChoice.chosen);
      expect(folders.visit.picked, 'Card');
      folders.next = 'Stick';
      expect(await job.choose(turnOn: true), FolderChoice.chosen);
      await settle();
      expect((folders.picked, folders.visit.picked), ('Stick', null));
      expect(folders.folders['Stick']!.files, hasLength(1));
    });

    test(
      'what came back from a folder that was only looked into does not count '
      'as backed up',
      () async {
        await turnOn();
        for (final isVisit in [false, true]) {
          await services.database.write((writer) async {
            final stored = await writer.setting(BackupJob.setting);
            await writer.setSetting(BackupJob.setting, {
              ...stored! as Map<String, Object?>,
              'covers': 'something else',
            });
          });
          await close();
          final had = made();
          await open(start: false);
          await job.start(
            after: RestoreNote(
              made: now(),
              plans: 0,
              workouts: 0,
              isFromFolder: true,
              isVisit: isVisit,
            ),
          );
          await settle();
          expect(made(), isVisit ? had + 1 : had);
        }
      },
    );

    test('only to get a backup back: it stays off', () async {
      expect(await job.choose(), FolderChoice.chosen);
      await workout();
      await settle();
      expect((job.isOn, job.folderName, made()), (false, 'Gym copies', 0));
    });
  });

  test(
    'turning it off: the files stay, the right goes, nothing is made',
    () async {
      await turnOn();
      await job.turnOff();
      await workout();
      await settle();
      expect((job.isOn, made(), folders.picked), (false, 1, null));
      await close();
      await open();
      expect((job.isOn, job.daysWithout), (false, null));
    },
  );

  test('turned off while one runs: it stays off', () async {
    await turnOn();
    await workout();
    expect(job.isRunning || made() == 1, isTrue);
    await job.turnOff();
    await settle();
    expect(job.isOn, isFalse);
    await job.look();
    expect(job.isOn, isFalse);
  });

  test('what is stored about it can be anything', () async {
    for (final Object it in [
      'on',
      [1],
      {'on': 'yes'},
      {'on': true, 'covers': 7, 'waiting_since_utc_ms': 1 << 60},
      {'on': true, 'waiting_since_utc_ms': 'x', 'choosing': 1},
    ]) {
      await services.database.write(
        (writer) => writer.setSetting(BackupJob.setting, it),
      );
      await settle();
      await close();
      await open();
      await settle();
      expect(job.isRead, isTrue, reason: '$it');
    }
  });

  group('the password', () {
    const password = 'three green lamps';

    /// How each file in the folder is locked, the oldest first.
    List<bool> locked() => [
      for (final it in folders.first.files.values)
        latin1.decode(it.take(600).toList()).contains('"salt"'),
    ];

    test('set, changed and removed: a new backup each time at once', () async {
      await turnOn();
      expect(job.password, BackupPasswordState.off);
      await job.setPassword(password);
      expect(job.isRunning, isTrue);
      await settle();
      expect(job.password, BackupPasswordState.on);
      expect(locked(), [false, true]);
      await job.setPassword('another one here');
      await settle();
      expect(locked(), [false, true, true]);
      await job.removePassword();
      await settle();
      expect(job.password, BackupPasswordState.off);
      expect(locked(), [false, true, true, false]);
      expect((job.failure, job.isWaiting), (null, false));
      // And nothing more by itself.
      await job.look();
      await settle();
      expect(made(), 4);
    });

    test('while a backup runs: that one is not the last word', () async {
      await turnOn();
      final go = Completer<void>();
      var isFirst = true;
      folders.whileWriting = () async {
        if (isFirst) {
          isFirst = false;
          await go.future;
        }
      };
      unawaited(job.backUp());
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await job.setPassword(password);
      go.complete();
      await settle();
      expect(locked(), [false, false, true]);
      expect(job.isWaiting, isFalse);
    });

    test(
      'the app is closed right after it was set: at the next start',
      () async {
        await turnOn();
        // Only what is stored, as if everything after it never came.
        final backups = job.backups!;
        await backups.setPassword(await backups.preparePassword(password));
        await close();
        await open();
        await settle();
        expect(locked(), [false, true]);
        await close();
        await open();
        await settle();
        expect(made(), 2);
      },
    );

    test('with the backup off only the next one gets it', () async {
      await job.setPassword(password);
      await settle();
      expect((job.password, made()), (BackupPasswordState.on, 0));
      await turnOn();
      expect(locked(), [true]);
      await job.turnOff();
      expect(job.password, BackupPasswordState.on);
    });

    test(
      'turned off and on: one more only if the password is another',
      () async {
        await turnOn();
        await job.setPassword(password);
        await settle();
        await job.turnOff();
        await turnOn();
        expect(made(), 2);
        await job.turnOff();
        await job.removePassword();
        await turnOn();
        expect(locked(), [false, true, false]);
      },
    );

    test('the database fails: thrown, and nothing is said to be on', () async {
      await turnOn();
      await services.database.write(
        (writer) => writer.run(
          'CREATE TRIGGER no BEFORE INSERT ON setting '
          "WHEN NEW.key = '${Backups.passwordSetting}' "
          "BEGIN SELECT RAISE(ABORT, 'test'); END",
        ),
      );
      await expectLater(job.setPassword(password), throwsException);
      expect(job.password, BackupPasswordState.off);
      await job.backUp();
      await settle();
      expect(locked(), [false, false]);
    });

    test('the key is gone: said at the next start, not after a week, and '
        'nothing is made until it is entered again', () async {
      await turnOn();
      await job.setPassword(password);
      await settle();
      expect(job.needsPassword, isFalse);
      await close();
      FolderKeyStore(folder).lose();
      await open();
      await settle();
      expect(job.needsPassword, isTrue);
      expect(job.failure, BackupFailure.passwordGone);
      expect(job.daysWithout, isNull);
      await workout();
      await settle();
      expect(made(), 2);
      await job.setPassword(password);
      await settle();
      expect((job.needsPassword, job.failure), (false, null));
      expect(locked(), [false, true, true]);
    });

    test('the key goes while the app is open, and comes back', () async {
      await turnOn();
      await job.setPassword(password);
      await settle();
      final keys = FolderKeyStore(folder);
      final stored = keys.file.readAsBytesSync();
      keys.lose();
      await workout();
      await settle();
      expect((job.needsPassword, made()), (true, 2));
      keys.file.writeAsBytesSync(stored);
      clock = clock.add(const Duration(hours: 2));
      await job.look();
      await settle();
      expect((job.needsPassword, job.failure, made()), (false, null, 3));
    });
  });

  test('every reason for a failure is told apart', () async {
    await turnOn();
    for (final (problem, failure) in [
      (PlaceProblem.full, BackupFailure.placeFull),
      (PlaceProblem.gone, BackupFailure.placeGone),
      (PlaceProblem.failed, BackupFailure.placeFailed),
    ]) {
      folders.first.before = (step, _) {
        if (step == 'write') throw PlaceException(problem);
      };
      await job.backUp();
      expect(job.failure, failure);
      expect(job.lastGood, isNotNull);
    }
  });
}
