// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/exercises/results.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../../features/exercises/samples.dart';
import '../../support/services.dart';

void main() {
  late Directory folder;
  late AppServices services;
  late JolokiloDatabase database;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder);
    database = services.database;
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  const main = {TrainedMuscle.chest: MuscleRole.main};

  test('all exercises: own by name, basic ones, the rest, none from the '
      'bin', () async {
    await database.write((writer) async {
      await addOwn(writer, id: 'o1', name: 'Zug am Seil');
      await addOwn(writer, id: 'o2', name: 'Ärmel hoch');
      await addOwn(writer, id: 'o3', name: 'In the bin');
      await writer.change(Exercises.table, 'o3', [
        Exercises.deletion(Deletion(DateTime.utc(2026, 12, 1))),
      ]);
    });
    final list = await services.exerciseList;
    final all = await database.knownExercises(list);
    expect(all.take(3).map((it) => it.id), ['o2', 'o1', 'squat']);
    expect(all, hasLength(list.byKey.length + 2));

    final own = all.first;
    expect((own.isOwn, own.checkState), (true, null));
    expect(own.nameIn('pl'), 'Ärmel hoch');
    // Main first, whatever the order they were stored in.
    expect(own.muscles.keys, [
      TrainedMuscle.frontShoulders,
      TrainedMuscle.chest,
      TrainedMuscle.triceps,
    ]);

    final squat = all[2];
    expect(squat.nameIn('de'), 'Kniebeuge');
    expect((squat.isBasic, squat.checkState), (true, CheckState.checked));
    final variation = all.firstWhere((it) => it.id == 'front_barbell_squat');
    expect(variation.nameIn('de'), 'Front Barbell Squat');
    expect(variation.checkState, CheckState.guess);
    expect(variation.variationOf, 'squat');
  });

  test('a single exercise is also found in the bin, and one that left the '
      'list keeps a name', () async {
    await database.write((writer) async {
      await addOwn(writer);
      await writer.change(Exercises.table, ownId, [
        Exercises.deletion(Deletion(DateTime.utc(2026, 12, 1))),
      ]);
      await writer.add(
        Exercises.table,
        const Exercise(
          id: 'old_machine_row',
          kind: ExerciseKind.reps,
          checkState: CheckState.notChecked,
        ),
      );
    });
    final list = await services.exerciseList;
    expect((await database.knownExercise(ownId, list))?.isOwn, isTrue);
    expect(
      (await database.knownExercise('old_machine_row', list))?.nameIn('de'),
      'old machine row',
    );
    expect(await database.knownExercise('nothing', list), isNull);
  });

  test('results: only finished workouts, no warm-ups, nothing from the '
      'bin', () async {
    await database.write((writer) async {
      await addWorkout(writer, '2026-12-10', 'squat', [
        set(150000, 1, warmup: true),
        set(100000, 8),
        set(100000, 9, deleted: true),
        // The app took it for a warm-up, the user said no.
        set(40000, 30, warmup: true, byUser: false),
        // The other way round.
        set(200000, 1, byUser: true),
      ]);
      await addWorkout(writer, '2026-12-17', 'squat', [set(90000, 8)]);
      await addWorkout(writer, '2026-12-18', 'squat', [
        set(300000, 1),
      ], deleted: true);
      await addWorkout(writer, '2026-12-19', 'bench_press', [set(500000, 1)]);
      await addWorkout(writer, '2026-12-20', 'squat', [
        set(400000, 1),
      ], finished: false);
    });
    final sets = await database.doneSets('squat');
    expect(sets, hasLength(3));
    final results = resultsSoFar(sets)!;
    expect((results.best.weightGrams, results.best.reps), (100000, 8));
    expect((results.latest.weightGrams, results.latest.reps), (90000, 8));
    expect(results.latestStarted.day, '2026-12-17');
    expect(resultsSoFar(await database.doneSets('row')), isNull);
  });

  test('an own exercise is added and changed as a whole', () async {
    final id = await database.addOwnExercise(
      name: 'Garage press',
      kind: ExerciseKind.reps,
      muscles: main,
    );
    expect(await database.isInUse(id), isFalse);
    await database.changeOwnExercise(
      id,
      name: 'Garage hold',
      kind: ExerciseKind.seconds,
      muscles: const {
        TrainedMuscle.lats: MuscleRole.main,
        TrainedMuscle.biceps: MuscleRole.light,
      },
    );
    final list = await services.exerciseList;
    final it = (await database.knownExercise(id, list))!;
    expect((it.nameIn('en'), it.kind), ('Garage hold', ExerciseKind.seconds));
    expect(it.muscles, {
      TrainedMuscle.lats: MuscleRole.main,
      TrainedMuscle.biceps: MuscleRole.light,
    });
  });

  test('once logged, the kind stays, whatever is asked for', () async {
    await database.write((writer) async {
      await addOwn(writer);
      await addWorkout(writer, '2026-12-10', ownId, [
        set(40000, 8, deleted: true),
      ]);
    });
    expect(await database.isInUse(ownId), isTrue);
    await database.changeOwnExercise(
      ownId,
      name: 'New name',
      kind: ExerciseKind.seconds,
      muscles: main,
    );
    final it = (await database.read.one(Exercises.table, ownId))!;
    expect((it.ownName, it.kind), ('New name', ExerciseKind.weightAndReps));
    final copy = (await database.read.all(WorkoutExercises.table)).single;
    expect(copy.exerciseName, 'As it was called');
  });

  test('a plan keeps the kind too, because its numbers belong to it', () async {
    await database.write((writer) async {
      await addOwn(writer);
      await writer.add(
        Plans.table,
        Plan(
          id: 'p',
          folderId: null,
          name: 'Push',
          position: 0,
          created: DateTime.utc(2026, 12, 1),
        ),
      );
      await writer.add(
        PlanExercises.table,
        const PlanExercise(
          id: 'pe',
          planId: 'p',
          exerciseId: ownId,
          position: 0,
          sets: 3,
          target: Effort(weightGrams: 40000, reps: 8),
          restSeconds: 90,
        ),
      );
    });
    expect(await database.isInUse(ownId), isTrue);
  });

  test("the app's own exercises can't be changed", () async {
    await expectLater(
      database.changeOwnExercise(
        'squat',
        name: 'x',
        kind: ExerciseKind.reps,
        muscles: main,
      ),
      throwsStateError,
    );
    final squat = (await database.read.one(Exercises.table, 'squat'))!;
    expect(squat.ownName, isNull);
  });
}
