// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Shared by the database tests: temporary folders, made-up records and the
/// child process that gets killed. No Flutter here, the child runs without it.
library;

import 'dart:io';

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_opener.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

DatabaseOpener openerFor(
  Directory folder, {
  Layout layout = jolokiloLayout,
  DatabaseFactory? factory,
}) =>
    DatabaseOpener(factory ?? databaseFactoryFfi, folder.path, layout: layout);

/// Does what Android does with a damaged file on a connection that can write.
/// When it is opened, the file is deleted and a new, empty one is opened,
/// without saying so. When a statement meets a damaged page later, the file and
/// all attached ones are deleted, the connection is closed, and the statement
/// fails (`DefaultDatabaseErrorHandler`; sqflite gives only read-only
/// connections another one).
///
/// And every transaction locks all other connections out, readers too: Android
/// makes `BEGIN EXCLUSIVE` out of any `BEGIN` (`SQLiteSession.executeSpecial`).
final class AndroidLikeFactory implements DatabaseFactory {
  AndroidLikeFactory([DatabaseFactory? factory])
    : _factory = factory ?? databaseFactoryFfi;

  final DatabaseFactory _factory;

  /// What was deleted because of damage.
  final deleted = <String>[];

  Future<void> _delete(String path) async {
    if (path == inMemoryDatabasePath) return;
    if (File(path).existsSync()) deleted.add(path);
    await _factory.deleteDatabase(path);
  }

  @override
  Future<Database> openDatabase(
    String path, {
    OpenDatabaseOptions? options,
  }) async {
    final database = await _factory.openDatabase(path, options: options);
    if (options?.readOnly ?? false) return database;
    try {
      await database.rawQuery('SELECT count(*) FROM sqlite_master');
      return _AndroidDatabase(database, this);
    } on DatabaseException catch (error) {
      if (!_isDamage(error)) rethrow;
      await database.close();
      await _delete(path);
      return _AndroidDatabase(
        await _factory.openDatabase(path, options: options),
        this,
      );
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// SQLITE_CORRUPT and SQLITE_NOTADB.
bool _isDamage(DatabaseException error) =>
    [11, 26].contains((error.getResultCode() ?? 0) & 0xFF);

base class _AndroidExecutor implements DatabaseExecutor {
  _AndroidExecutor(this._executor);
  final DatabaseExecutor _executor;
  late final _AndroidDatabase _android;

  Future<R> _run<R>(Future<R> Function() statement) async {
    try {
      return await statement();
    } on DatabaseException catch (error) {
      if (_isDamage(error)) await _android._onDamage();
      rethrow;
    }
  }

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {
    if (sql.startsWith('ATTACH')) {
      _android._files.add(arguments!.single! as String);
    }
    await _run(() => _executor.execute(sql, arguments));
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) => _run(() => _executor.rawQuery(sql, arguments));

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) => _run(
    () => _executor.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
    ),
  );

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _run(() => _executor.insert(table, values));

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _run(
    () => _executor.update(table, values, where: where, whereArgs: whereArgs),
  );

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _run(() => _executor.delete(table, where: where, whereArgs: whereArgs));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _AndroidTransaction extends _AndroidExecutor
    implements Transaction {
  _AndroidTransaction(super._executor, _AndroidDatabase database) {
    _android = database;
  }
}

final class _AndroidDatabase extends _AndroidExecutor implements Database {
  _AndroidDatabase(Database super._executor, this._factory) {
    _android = this;
    _files.add(_database.path);
  }

  final AndroidLikeFactory _factory;
  final _files = <String>[];
  var _isGone = false;

  Database get _database => _executor as Database;

  Future<void> _onDamage() async {
    if (_isGone) return;
    _isGone = true;
    // Closing has to wait for a transaction that may still run here; the files
    // are gone at once.
    for (final file in _files) {
      if (file == inMemoryDatabasePath) continue;
      if (File(file).existsSync()) _factory.deleted.add(file);
      for (final suffix in ['', '-journal', '-wal', '-shm']) {
        final it = File('$file$suffix');
        if (it.existsSync()) it.deleteSync();
      }
    }
  }

  @override
  Future<R> _run<R>(Future<R> Function() statement) {
    if (_isGone) throw StateError('database_closed');
    return super._run(statement);
  }

  @override
  Future<R> transaction<R>(
    Future<R> Function(Transaction transaction) action, {
    bool? exclusive,
  }) => _run(
    () => _database.transaction(
      (it) => action(_AndroidTransaction(it, this)),
      exclusive: true,
    ),
  );

  @override
  Future<R> readTransaction<R>(
    Future<R> Function(Transaction transaction) action,
  ) => _run(
    () => _database.readTransaction(
      (it) => action(_AndroidTransaction(it, this)),
    ),
  );

  @override
  String get path => _database.path;

  @override
  Future<void> close() => _database.close();
}

DateTime utc(String time) => DateTime.parse('${time}Z');
Moment berlin(String time) => Moment(utc(time), offsetMinutes: 60);

/// Made-up records that fill every table and, taken together, every column.
Map<RecordTable<Object?>, List<Object?>> sampleRecords() => {
  Exercises.table: [
    const Exercise(
      id: 'bench_press',
      kind: ExerciseKind.weightAndReps,
      equipment: 'barbell',
      checkState: CheckState.guess,
    ),
    Exercise(
      id: 'e1',
      ownName: 'Hängen an der Tür',
      kind: ExerciseKind.seconds,
      deletion: Deletion(utc('2026-12-01T10:00:00')),
    ),
  ],
  MuscleUses.ofExercises: [
    const MuscleUse('bench_press', TrainedMuscle.chest, MuscleRole.main),
    const MuscleUse('bench_press', TrainedMuscle.triceps, MuscleRole.helping),
    const MuscleUse('e1', TrainedMuscle.neck, MuscleRole.light),
  ],
  Folders.table: [
    const Folder(
      id: 'f1',
      name: 'Push Pull Legs',
      position: 0,
      isCurrent: true,
    ),
    Folder(
      id: 'f2',
      name: 'Holiday',
      position: 1,
      deletion: Deletion(utc('2026-12-20T08:00:00')),
    ),
  ],
  Plans.table: [
    Plan(
      id: 'p1',
      folderId: 'f1',
      name: 'Push',
      position: 0,
      timesPerWeek: 2,
      created: utc('2026-10-01T12:00:00'),
    ),
    Plan(
      id: 'p2',
      folderId: 'f2',
      name: 'Arms only',
      position: 3,
      created: utc('2019-03-01T12:00:00'),
      archived: utc('2019-12-01T12:00:00'),
      deletion: Deletion(utc('2026-12-20T08:00:00'), withId: 'f2'),
    ),
  ],
  PlanExercises.table: [
    PlanExercise(
      id: 'pe1',
      planId: 'p1',
      exerciseId: 'bench_press',
      position: 0,
      sets: 4,
      target: const Effort(weightGrams: 82500, reps: 8),
      restSeconds: 120,
      weightInAllPlans: true,
      numbersChanged: utc('2026-12-24T17:00:00'),
    ),
    const PlanExercise(
      id: 'pe2',
      planId: 'p1',
      exerciseId: 'e1',
      position: 1,
      sets: 3,
      target: Effort(seconds: 40),
      restSeconds: 60,
    ),
  ],
  SetGoalRows.ofPlans: [
    const SetGoal('pe1', 1, Effort(weightGrams: 60000, reps: 12)),
    const SetGoal('pe1', 2, Effort(weightGrams: 75000, reps: 10)),
    const SetGoal('pe1', 3, Effort(weightGrams: 82500, reps: 8)),
    const SetGoal('pe1', 4, Effort(reps: 15)),
    const SetGoal('pe2', 1, Effort(seconds: 40)),
    const SetGoal('pe2', 2, Effort(seconds: 30)),
    const SetGoal('pe2', 3, Effort(seconds: 20)),
  ],
  Workouts.table: [
    Workout(
      id: 'w1',
      planId: 'p1',
      folderId: 'f1',
      planName: 'Push',
      folderName: 'Push Pull Legs',
      started: berlin('2026-12-24T22:50:00'),
      ended: berlin('2026-12-24T23:40:00.250'),
      note: 'Late, but good',
      deletion: Deletion(utc('2026-12-25T09:00:00')),
    ),
    Workout(
      id: 'w2',
      planId: null,
      folderId: null,
      planName: null,
      folderName: null,
      started: berlin('2026-12-28T17:00:00'),
    ),
  ],
  WorkoutExercises.table: [
    WorkoutExercise(
      id: 'we1',
      workoutId: 'w1',
      exerciseId: 'bench_press',
      exerciseName: 'Bench press',
      kind: ExerciseKind.weightAndReps,
      position: 0,
      planned: PlannedCopy(
        sets: 4,
        target: const Effort(weightGrams: 80000, reps: 8),
        restSeconds: 120,
        numbersChanged: utc('2026-12-01T17:00:00'),
      ),
      note: 'Bench on step 3',
    ),
    const WorkoutExercise(
      id: 'we2',
      workoutId: 'w2',
      exerciseId: null,
      exerciseName: 'Plank',
      kind: ExerciseKind.seconds,
      position: 1,
      planned: PlannedCopy(
        sets: 3,
        target: Effort(seconds: 40),
        restSeconds: 60,
      ),
    ),
    const WorkoutExercise(
      id: 'we3',
      workoutId: 'w2',
      exerciseId: 'bench_press',
      exerciseName: 'Bench press',
      kind: ExerciseKind.weightAndReps,
      position: 2,
    ),
  ],
  MuscleUses.ofWorkouts: [
    const MuscleUse('we1', TrainedMuscle.chest, MuscleRole.main),
    const MuscleUse('we2', TrainedMuscle.abs, MuscleRole.main),
  ],
  SetGoalRows.ofWorkouts: [
    const SetGoal('we1', 1, Effort(weightGrams: 80000, reps: 8)),
    const SetGoal('we1', 2, Effort(weightGrams: 70000, reps: 10)),
    const SetGoal('we1', 3, Effort(weightGrams: 60000, reps: 12)),
    const SetGoal('we1', 4, Effort(weightGrams: 60000, reps: 12)),
    const SetGoal('we2', 1, Effort(seconds: 20)),
    const SetGoal('we2', 2, Effort(seconds: 30)),
    const SetGoal('we2', 3, Effort(seconds: 40)),
  ],
  LoggedSets.table: [
    LoggedSet(
      id: 's1',
      workoutExerciseId: 'we1',
      position: 1,
      done: const Effort(weightGrams: 1250, reps: 12),
      logged: berlin('2026-12-24T22:58:00'),
      isWarmup: true,
      warmupByUser: false,
      note: 'Slow',
      from: LoggedFrom.notification,
    ),
    LoggedSet(
      id: 's2',
      workoutExerciseId: 'we2',
      position: 1,
      done: const Effort(seconds: 41),
      logged: berlin('2026-12-28T17:05:00'),
    ),
    LoggedSet(
      id: 's3',
      workoutExerciseId: 'we2',
      position: 2,
      done: const Effort(seconds: 12),
      logged: berlin('2026-12-28T17:07:00'),
      deletion: Deletion(utc('2026-12-28T17:08:00')),
    ),
  ],
  RunningRests.table: [
    RunningRest(
      workoutId: 'w2',
      setId: 's2',
      started: utc('2026-12-28T17:05:00'),
      ends: utc('2026-12-28T17:06:00'),
    ),
  ],
  CardioEntries.table: [
    CardioEntry(
      id: 'c1',
      activity: 'running',
      when: berlin('2026-12-26T09:00:00'),
      durationSeconds: 2100,
      distanceMetres: 5200,
      note: 'Rain',
    ),
    CardioEntry(
      id: 'c2',
      activity: 'other',
      when: berlin('2026-12-27T09:00:00'),
      durationSeconds: 600,
      deletion: Deletion(utc('2026-12-27T10:00:00')),
    ),
  ],
  BodyParts.table: [
    const BodyPart(id: 'weight', unit: BodyUnit.grams, position: 0),
    const BodyPart(
      id: 'body_fat',
      unit: BodyUnit.hundredthPercent,
      position: 1,
    ),
    BodyPart(
      id: 'b1',
      ownName: 'Neck',
      unit: BodyUnit.millimetres,
      position: 2,
      deletion: Deletion(utc('2026-12-27T10:00:00')),
    ),
  ],
  Measurements.table: [
    Measurement(
      id: 'm1',
      bodyPartId: 'weight',
      value: 80950,
      when: berlin('2026-12-28T06:00:00'),
    ),
    Measurement(
      id: 'm2',
      bodyPartId: 'b1',
      value: 385,
      when: berlin('2026-12-20T06:00:00'),
      deletion: Deletion(utc('2026-12-27T10:00:00'), withId: 'b1'),
    ),
  ],
  ProgressTests.table: [
    ProgressTest(
      id: 't1',
      exerciseId: 'bench_press',
      planExerciseId: 'pe1',
      change: 'one_more_set',
      setsBefore: 4,
      before: const Effort(weightGrams: 80000, reps: 8, seconds: 1),
      setsAfter: 5,
      after: const Effort(weightGrams: 82500, reps: 9, seconds: 2),
      started: berlin('2026-10-01T17:00:00'),
      endsDay: '2026-11-26',
      ended: berlin('2026-11-27T17:00:00'),
      result: 'worked',
      decision: 'kept',
    ),
    ProgressTest(
      id: 't2',
      exerciseId: 'bench_press',
      change: 'more_weight',
      started: berlin('2026-12-01T17:00:00'),
      endsDay: '2027-01-26',
    ),
  ],
  ProgressAnswers.table: [
    ProgressAnswer(
      id: 'a1',
      exerciseId: 'bench_press',
      question: 'why_weaker',
      answer: 'pain',
      asked: berlin('2026-12-01T18:00:00'),
      askAgainDay: '2026-12-15',
    ),
    ProgressAnswer(
      id: 'a2',
      muscle: TrainedMuscle.chest,
      question: 'too_much',
      asked: berlin('2026-12-02T18:00:00'),
    ),
  ],
  CarefulWiths.table: [
    const CarefulWith(
      id: 'g1',
      region: 'lower_back',
      sinceDay: '2026-11-01',
      untilDay: '2026-12-01',
    ),
    const CarefulWith(id: 'g2', region: 'knee', sinceDay: '2026-12-02'),
  ],
  BackupRuns.table: [
    BackupRun(
      id: 'r1',
      place: 'folder',
      when: berlin('2026-12-24T23:45:00'),
      failure: 'full',
    ),
    BackupRun(id: 'r2', place: 'folder', when: berlin('2026-12-28T18:00:00')),
  ],
};

/// Those that came with version 2 of the layout.
final tablesOfVersion2 = [SetGoalRows.ofPlans, SetGoalRows.ofWorkouts];
final tablesOfVersion1 = [
  for (final it in recordTables)
    if (!tablesOfVersion2.contains(it)) it,
];

Future<void> fill(
  JolokiloDatabase database, {
  List<RecordTable<Object?>>? tables,
}) => database.write((writer) async {
  for (final table in tables ?? recordTables) {
    for (final record in sampleRecords()[table]!) {
      await writer.add(table, record);
    }
  }
  await writer.setSetting('language', 'pl');
});

/// Everything in the database as text, to compare before and after.
Future<String> contents(
  JolokiloDatabase database, {
  List<RecordTable<Object?>>? tables,
}) async {
  final text = StringBuffer();
  for (final table in tables ?? recordTables) {
    text.writeln(table.name);
    for (final record in await database.read.all(
      table,
      bin: Bin.included,
      orderBy: '1, 2',
    )) {
      text.writeln('  ${table.columnsOf(record)}');
    }
  }
  final settings = await database.read.sql(
    'SELECT * FROM setting ORDER BY key',
  );
  text.writeln('setting $settings');
  return '$text';
}
