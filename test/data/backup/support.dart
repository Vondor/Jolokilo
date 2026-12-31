// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Places that fail on purpose, and databases with made-up content. No Flutter
/// here, the child that gets killed runs without it.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/columns.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:jolokilo/platform/backup/key_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support.dart';

/// Keeps the files in memory.
final class MemoryPlace implements BackupPlace {
  final files = <String, Uint8List>{};

  /// What was done, such as `write`, in order.
  final log = <String>[];

  /// Runs before each step with its name and the file; can throw.
  void Function(String step, String? name)? before;

  /// Runs after each step that worked.
  void Function(String step, String? name)? after;

  /// This step never answers.
  String? silent;

  /// Changes what arrives, as a bad card would.
  Uint8List Function(Uint8List bytes)? spoil;

  Future<R> _do<R>(String step, String? name, Future<R> Function() act) async {
    log.add(step);
    before?.call(step, name);
    if (step == silent) await Completer<void>().future;
    final result = await act();
    after?.call(step, name);
    return result;
  }

  @override
  Future<List<PlacedFile>> list() => _do(
    'list',
    null,
    () async => [
      for (final MapEntry(:key, :value) in files.entries)
        (name: key, bytes: value.length),
    ],
  );

  @override
  Future<void> write(String name, File from) => _do('write', name, () async {
    if (files.containsKey(name)) throw const PlaceException(.failed);
    final bytes = await from.readAsBytes();
    files[name] = spoil?.call(bytes) ?? bytes;
  });

  @override
  Future<void> read(String name, File to) => _do('read', name, () async {
    final bytes = files[name];
    if (bytes == null) throw const PlaceException(.noSuchFile);
    await to.writeAsBytes(bytes);
  });

  @override
  Future<void> delete(String name) => _do('delete', name, () async {
    if (files.remove(name) == null) throw const PlaceException(.noSuchFile);
  });
}

/// A folder of the computer, for the child that gets killed.
final class FolderPlace implements BackupPlace {
  FolderPlace(this.folder);
  final Directory folder;

  File _file(String name) => File('${folder.path}/$name');

  @override
  Future<List<PlacedFile>> list() async => [
    for (final file in folder.listSync().whereType<File>())
      (name: file.uri.pathSegments.last, bytes: file.lengthSync()),
  ];

  @override
  Future<void> write(String name, File from) => from.copy(_file(name).path);

  @override
  Future<void> read(String name, File to) => _file(name).copy(to.path);

  @override
  Future<void> delete(String name) => _file(name).delete();
}

/// Android's Keystore, without Android: a file in the folder of the app, so that
/// it is still there after the next start, also for the child that gets killed.
final class FolderKeyStore implements KeyStore {
  FolderKeyStore(Directory folder) : file = File('${folder.path}/its-key');
  final File file;

  var refuses = false;

  /// Run before and after `write` and `clear`; can throw.
  Future<void> Function(String step)? before;
  Future<void> Function(String step)? after;

  /// Changes what is stored.
  Uint8List Function(Uint8List key)? spoil;

  void _refuse() {
    if (refuses) throw const KeyStoreProblem('test');
  }

  @override
  Future<Uint8List?> read() async {
    _refuse();
    if (!file.existsSync()) return null;
    final bytes = file.readAsBytesSync();
    if (bytes.isEmpty) throw const KeyStoreProblem('unreadable');
    return bytes;
  }

  @override
  Future<void> write(Uint8List key) async {
    _refuse();
    await before?.call('write');
    file.writeAsBytesSync(spoil?.call(key) ?? key);
    await after?.call('write');
  }

  @override
  Future<void> clear() async {
    _refuse();
    await before?.call('clear');
    if (file.existsSync()) file.deleteSync();
    await after?.call('clear');
  }

  /// As after the phone lost what opens it.
  void lose() => file.writeAsBytesSync(const []);

  /// Only for the letters of the tests; `tools/check_backup_folder.py` asks
  /// a real Android.
  @override
  Future<String> composed(String text) async {
    _refuse();
    return text.replaceAll('u\u0308', 'ü').replaceAll('z\u0307', 'ż');
  }
}

/// A test has to wait for each key.
const cheap = (memoryKib: 8, passes: 1);

BackupPassword passwordIn(Directory folder, {KeyStore? keys}) =>
    BackupPassword(store: keys ?? FolderKeyStore(folder), cost: cheap);

/// What went wrong in the backups of this test, for a look when it fails.
final problems = <String>[];

Backups backupsOf(
  Directory folder,
  JolokiloDatabase? database, {
  Layout layout = jolokiloLayout,
  DatabaseFactory? factory,
  Moment Function() now = Moment.now,
  void Function(Object error, StackTrace trace)? onProblem,
  Duration answerWithin = const Duration(minutes: 2),
  KeyStore? keys,
}) => Backups(
  factory: factory ?? databaseFactoryFfi,
  folder: folder.path,
  database: database,
  password: passwordIn(folder, keys: keys),
  layout: layout,
  now: now,
  answerWithin: answerWithin,
  onProblem: onProblem ?? (error, trace) => problems.add('$error\n$trace'),
);

/// Everything stored, row by row and in order, except what belongs to the
/// backups themselves and to the phone.
Future<String> training(JolokiloDatabase database) async {
  final text = StringBuffer();
  for (final table in [for (final it in recordTables) it.name, 'setting']) {
    if (table == BackupRuns.table.name) continue;
    final rows = await database.read.sql(
      'SELECT rowid AS _row, * FROM $table '
      '${table == 'setting' ? 'WHERE key NOT IN (${_ofPhone()}) ' : ''}'
      'ORDER BY ${table == 'setting' ? 'key' : 'rowid'}',
    );
    text.writeln(table);
    for (final Row(:columns) in rows) {
      text.writeln(
        '  ${{for (final MapEntry(:key, :value) in columns.entries)
          if (table != 'setting' || key != '_row') key: value}}',
      );
    }
  }
  return '$text';
}

String _ofPhone() => [
  for (final it in [Backups.seriesSetting, ...Backups.settingsOfPhone]) "'$it'",
].join(', ');

/// The sample has a workout that runs; most tests need it finished.
Future<void> finishWorkout(JolokiloDatabase database) =>
    database.write((writer) async {
      await writer.run('DELETE FROM running_rest');
      await writer.change(Workouts.table, 'w2', [
        Workouts.ended(berlin('2026-12-28T18:00:00')),
      ]);
    });

/// A database with random content that keeps the rules of the layout.
Future<void> fillRandomly(JolokiloDatabase database, Random random) =>
    database.write((writer) async {
      var ids = 0;
      String id(String kind) => '$kind-${ids++}-${random.nextInt(1 << 32)}';
      T one<T>(List<T> of) => of[random.nextInt(of.length)];
      String text() => one([
        'Drücken',
        'Żuraw 🏋️‍♀️',
        "it's; DROP TABLE plan --",
        'line\nbreak\ttab',
        '"quoted" \\ %s ?1',
        'x' * (1 + random.nextInt(9000)),
        '\u{10FFFF}\u200B-',
      ]);
      DateTime time() => DateTime.fromMillisecondsSinceEpoch(
        random.nextInt(1 << 32) * 900 - 86400000000,
        isUtc: true,
      );
      Moment moment() =>
          Moment(time(), offsetMinutes: random.nextInt(1600) - 720);
      Deletion? deletion() => random.nextInt(4) == 0 ? Deletion(time()) : null;
      Effort effort() => random.nextBool()
          ? Effort(
              weightGrams: random.nextBool() ? random.nextInt(1 << 32) : null,
              reps: random.nextInt(100),
            )
          : Effort(seconds: random.nextInt(9000));

      Future<void> addGoals(RecordTable<SetGoal> table, String owner) async {
        if (random.nextBool()) return;
        for (var set = 1 + random.nextInt(9); set > 0; set--) {
          await writer.add(table, SetGoal(owner, set, effort()));
        }
      }

      final exercises = <String>[];
      final folders = <String>[];
      final plans = <String>[];
      for (var i = random.nextInt(6); i >= 0; i--) {
        exercises.add(id('e'));
        await writer.add(
          Exercises.table,
          Exercise(
            id: exercises.last,
            ownName: text(),
            kind: one(ExerciseKind.values),
            deletion: deletion(),
          ),
        );
        await writer.add(
          MuscleUses.ofExercises,
          MuscleUse(
            exercises.last,
            one(TrainedMuscle.values),
            one(MuscleRole.values),
          ),
        );
        folders.add(id('f'));
        await writer.add(
          Folders.table,
          Folder(
            id: folders.last,
            name: text(),
            position: random.nextInt(5),
            deletion: deletion(),
          ),
        );
      }
      for (var i = random.nextInt(8); i > 0; i--) {
        plans.add(id('p'));
        await writer.add(
          Plans.table,
          Plan(
            id: plans.last,
            folderId: random.nextBool() ? one(folders) : null,
            name: text(),
            position: random.nextInt(9),
            created: time(),
            deletion: deletion(),
          ),
        );
        final planExercise = id('pe');
        await writer.add(
          PlanExercises.table,
          PlanExercise(
            id: planExercise,
            planId: plans.last,
            exerciseId: one(exercises),
            position: 0,
            sets: 1 + random.nextInt(9),
            target: effort(),
            restSeconds: random.nextInt(600),
          ),
        );
        await addGoals(SetGoalRows.ofPlans, planExercise);
      }
      for (var i = random.nextInt(25); i > 0; i--) {
        final workout = id('w');
        await writer.add(
          Workouts.table,
          Workout(
            id: workout,
            planId: plans.isEmpty ? null : one(plans),
            folderId: null,
            planName: text(),
            folderName: null,
            started: moment(),
            ended: moment(),
            note: random.nextBool() ? text() : null,
            deletion: deletion(),
          ),
        );
        final exercise = id('we');
        await writer.add(
          WorkoutExercises.table,
          WorkoutExercise(
            id: exercise,
            workoutId: workout,
            exerciseId: random.nextBool() ? one(exercises) : null,
            exerciseName: text(),
            kind: one(ExerciseKind.values),
            position: 0,
          ),
        );
        await addGoals(SetGoalRows.ofWorkouts, exercise);
        for (var set = random.nextInt(6); set > 0; set--) {
          await writer.add(
            LoggedSets.table,
            LoggedSet(
              id: id('s'),
              workoutExerciseId: exercise,
              position: set,
              done: effort(),
              logged: moment(),
              deletion: deletion(),
            ),
          );
        }
      }
      for (var i = random.nextInt(4); i > 0; i--) {
        await writer.setSetting(id('setting'), [text(), random.nextInt(99)]);
      }
    });
