// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_problem.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/data/exercises/exercise_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../support.dart';

ListedExercise listed(
  String key, {
  String equipment = 'barbell',
  CheckState checkState = CheckState.notChecked,
  ExerciseKind kind = ExerciseKind.weightAndReps,
  Map<TrainedMuscle, MuscleRole> muscles = const {
    TrainedMuscle.chest: MuscleRole.main,
  },
}) => ListedExercise(
  key: key,
  names: {'en': key},
  kind: kind,
  equipment: equipment,
  checkState: checkState,
  muscles: muscles,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  JolokiloDatabase? database;

  setUp(() => folder = Directory.systemTemp.createTempSync('jolokilo'));
  tearDown(() async {
    await database?.close();
    database = null;
    folder.deleteSync(recursive: true);
  });

  Future<JolokiloDatabase> open(
    Future<String> Function() loadList, {
    String version = '1',
    List<Object>? problems,
  }) async => database = await openWithExercises(
    openerFor(folder),
    loadList: loadList,
    onListProblem: (error, trace) =>
        problems == null ? fail('$error') : problems.add(error),
    version: version,
  );

  /// Every row of every table, without the exercises of the app.
  Future<Map<String, List<Object?>>> everythingOfTheUser() async => {
    for (final table in recordTables)
      table.name: [
        for (final row in await database!.read.sql(switch (table.name) {
          'exercise' => 'SELECT * FROM exercise WHERE own_name IS NOT NULL',
          'exercise_muscle' =>
            'SELECT * FROM exercise_muscle WHERE exercise_id IN '
                '(SELECT id FROM exercise WHERE own_name IS NOT NULL)',
          final name => 'SELECT * FROM $name',
        }))
          row.columns,
      ],
  };

  Future<Map<TrainedMuscle, MuscleRole>> musclesOf(String key) async => {
    for (final use in await database!.read.all(
      MuscleUses.ofExercises,
      where: [
        {'exercise_id': key},
      ],
    ))
      use.muscle: use.role,
  };

  test('the first start stores the whole list, the next one reads nothing, '
      'and both are quick', () async {
    final text = await rootBundle.loadString(ExerciseList.asset);
    final list = ExerciseList.parse(text);

    // The time of an empty database, to see what the list adds.
    final plain = Stopwatch()..start();
    await (await openerFor(folder).open()).close();
    plain.stop();

    final first = Stopwatch()..start();
    await open(() async => text);
    first.stop();
    final stored = await database!.read.all(Exercises.table);
    expect({for (final it in stored) it.id}, list.byKey.keys.toSet());
    for (final it in stored) {
      final want = list.byKey[it.id]!;
      expect(it.isOwn, isFalse);
      expect(
        (it.kind, it.equipment, it.checkState),
        (want.kind, want.equipment, want.checkState),
      );
    }
    final uses = await database!.read.all(MuscleUses.ofExercises);
    expect(
      {for (final it in uses) (it.ownerId, it.muscle, it.role)},
      {
        for (final it in list.exercises)
          for (final use in it.muscles.entries) (it.key, use.key, use.value),
      },
    );
    await database!.close();

    final next = Stopwatch()..start();
    await open(() async => fail('The list was read again'));
    next.stop();
    // Only printed: a limit would fail on a busy computer, not on a slow app.
    // ignore: avoid_print
    print(
      'Making the database ${plain.elapsedMilliseconds} ms, first start with '
      '${list.byKey.length} exercises ${first.elapsedMilliseconds} ms, '
      'next start ${next.elapsedMilliseconds} ms',
    );
  });

  test('an update adds and corrects, and leaves everything of the user as it '
      'was', () async {
    database = await openerFor(folder).open();
    // Has bench_press of the app in a plan and in workouts.
    await fill(database!);
    final before = await everythingOfTheUser();
    expect(before['plan_exercise'], isNotEmpty);
    expect(before['workout_exercise_muscle'], isNotEmpty);

    await storeExerciseList(
      database!,
      ExerciseList([listed('bench_press'), listed('row'), listed('dips')]),
      '1',
    );
    await storeExerciseList(
      database!,
      ExerciseList([
        listed(
          'bench_press',
          equipment: 'machine',
          checkState: CheckState.checked,
          kind: ExerciseKind.reps,
          muscles: const {
            TrainedMuscle.chest: MuscleRole.helping,
            TrainedMuscle.neck: MuscleRole.light,
          },
        ),
        listed('row'),
        listed('plank', kind: ExerciseKind.seconds),
      ]),
      '2',
    );

    expect(await everythingOfTheUser(), before);
    final bench = (await database!.read.one(Exercises.table, 'bench_press'))!;
    expect(bench.equipment, 'machine');
    expect(bench.checkState, CheckState.checked);
    // Sets were logged with it.
    expect(bench.kind, ExerciseKind.weightAndReps);
    expect(await musclesOf('bench_press'), {
      TrainedMuscle.chest: MuscleRole.helping,
      TrainedMuscle.neck: MuscleRole.light,
    });
    expect(
      (await database!.read.one(Exercises.table, 'plank'))!.kind,
      ExerciseKind.seconds,
    );
    // No longer listed, but a plan could use it.
    expect(await database!.read.one(Exercises.table, 'dips'), isNotNull);
  });

  test('an exercise of the list that is in the bin is corrected and stays '
      'there', () async {
    database = await openerFor(folder).open();
    await storeExerciseList(database!, ExerciseList([listed('row')]), '1');
    final deletion = Deletion(utc('2026-12-20T08:00:00'));
    await database!.write(
      (writer) =>
          writer.change(Exercises.table, 'row', [Exercises.deletion(deletion)]),
    );

    await storeExerciseList(
      database!,
      ExerciseList([
        listed(
          'row',
          equipment: 'cable',
          muscles: const {TrainedMuscle.lats: MuscleRole.main},
        ),
      ]),
      '2',
    );

    expect(await database!.read.all(Exercises.table), isEmpty);
    final row = (await database!.read.all(
      Exercises.table,
      bin: Bin.only,
    )).single;
    expect(row.deletion?.time, deletion.time);
    expect(row.equipment, 'cable');
    expect(await musclesOf('row'), {TrainedMuscle.lats: MuscleRole.main});
  });

  test("an own exercise with a key of the list stays the user's", () async {
    database = await openerFor(folder).open();
    const own = Exercise(id: 'row', ownName: 'Mine', kind: ExerciseKind.reps);
    await database!.write((writer) => writer.add(Exercises.table, own));
    await storeExerciseList(database!, ExerciseList([listed('row')]), '1');
    final after = (await database!.read.one(Exercises.table, 'row'))!;
    expect((after.ownName, after.kind), ('Mine', ExerciseKind.reps));
    expect(await musclesOf('row'), isEmpty);
  });

  test('a list that cannot be stored does not keep the app closed, and the '
      'next start tries again', () async {
    final problems = <Object>[];
    await open(() async => 'no list', problems: problems);
    expect(problems.single, isFormatException);
    expect(await database!.read.all(Exercises.table), isEmpty);
    await database!.close();

    final text = await rootBundle.loadString(ExerciseList.asset);
    await open(() async => text);
    expect(await database!.read.all(Exercises.table), isNotEmpty);
  });

  test('a full phone is said as such', () async {
    await expectLater(
      open(
        () async => throw const FileSystemException('', '', OSError('', 28)),
      ),
      throwsA(
        isA<DatabaseProblem>().having(
          (it) => it.kind,
          'kind',
          DatabaseProblemKind.phoneFull,
        ),
      ),
    );
  });
}
