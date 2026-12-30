// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/muscles/current_split.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/muscle_balance.dart';
import 'package:jolokilo/domain/muscles/planned_sets.dart';
import 'package:jolokilo/domain/plans/starter_plans.dart';

import '../../features/muscles/sample_split.dart';
import '../../support/services.dart';

void main() {
  late Directory folder;
  late AppServices services;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder);
  });
  tearDown(() async {
    await services.database.close();
    folder.deleteSync(recursive: true);
  });

  Future<CurrentSplit> read() async =>
      services.database.currentSplit(await services.exerciseList);
  Future<MuscleBalance> balance() async {
    final split = await read();
    return plannedBalance(split.folder!, split.plans);
  }

  Future<int> setsOf(TrainedMuscle muscle) async =>
      (await balance()).muscles[muscle]!.perWeek.hundredths ~/ 100;

  test('says whether there is anything to mark', () async {
    var split = await read();
    expect(
      (split.folder, split.plans.length, split.hasPlans),
      (null, 0, false),
    );
    await services.database.write(
      (writer) => fillSplit(writer, isCurrent: false),
    );
    split = await read();
    expect((split.folder, split.plans.length, split.hasPlans), (null, 0, true));
  });

  test('a plan without a folder is something, too', () async {
    await services.database.write(
      (writer) => addPlan(writer, 'loose', 'Loose', const {}, folder: null),
    );
    expect((await read()).hasPlans, isTrue);
  });

  test('has the same plans and exercises as the pages of the plans', () async {
    await services.database.write(fillSplit);
    final split = await read();
    expect(
      [for (final it in split.plans) it.plan.name],
      ['Push', 'Pull', 'Legs'],
    );
    final editor = PlanEditor(services.database);
    for (final it in split.plans) {
      final alone = (await editor.read(
        it.plan.id,
        await services.exerciseList,
      ))!;
      expect(
        [for (final e in it.exercises) (e.planned.id, e.exercise.nameIn('en'))],
        [
          for (final e in alone.exercises)
            (e.planned.id, e.exercise.nameIn('en')),
        ],
      );
      expect(it.muscles, alone.muscles);
    }
  });

  test('archive, bin, other folders and no folder do not count', () async {
    final gone = DateTime.utc(2026, 12);
    await services.database.write((writer) async {
      await fillSplit(writer);
      const sets = {'press': 9};
      await addPlan(writer, 'old', 'Old', sets, archived: gone);
      await addPlan(writer, 'bin', 'Bin', sets, deletion: Deletion(gone));
      await addPlan(writer, 'away', 'Away', sets, folder: 'other');
      await addPlan(writer, 'loose', 'Loose', sets, folder: null);
    });
    expect((await read()).plans, hasLength(3));
    expect(await setsOf(TrainedMuscle.chest), 10);
  });

  test('follows a move, the archive, the bin and another folder', () async {
    await services.database.write(fillSplit);
    final store = PlanStore(services.database);
    for (final step in [
      () => store.movePlan('push', folderId: 'other'),
      () => store.archivePlan('push'),
      () => store.binPlan('push'),
    ]) {
      final undo = await step();
      expect(await setsOf(TrainedMuscle.chest), 0);
      await undo();
      expect(await setsOf(TrainedMuscle.chest), 10);
    }
    await store.trainNow('other');
    expect((await read()).folder!.id, 'other');
    expect((await read()).plans, isEmpty);
  });

  test('an own exercise in the bin still counts while a plan has it', () async {
    await services.database.write(fillSplit);
    await services.database.binOwnExercise('press', now: DateTime.utc(2026));
    expect(await setsOf(TrainedMuscle.chest), 10);
  });

  test('a corrected exercise changes the balance at once', () async {
    await services.database.write(fillSplit);
    await services.database.changeOwnExercise(
      'press',
      name: 'Press',
      kind: ExerciseKind.weightAndReps,
      muscles: {TrainedMuscle.calves: MuscleRole.helping},
    );
    expect(await setsOf(TrainedMuscle.chest), 0);
    expect(await setsOf(TrainedMuscle.calves), 5);
  });

  test('names the exercises that are not checked yet', () async {
    await services.database.write(fillSplit);
    expect([
      for (final it in (await balance()).notChecked) it.exerciseId,
    ], notCheckedOnes);
  });

  test('every starter choice starts at once a week, without a gap', () async {
    final store = PlanStore(services.database);
    for (final choice in StarterChoice.values) {
      await store.addStarterPlans(
        choice,
        folderName: choice.name,
        nameOf: (plan) => plan.name,
      );
      final split = await read();
      expect({for (final it in split.plans) it.plan.timesPerWeek}, {1});
      expect(
        [
          for (final it in (await balance()).muscles.values)
            if (it.perWeek.isNone) it.muscle,
        ],
        isEmpty,
        reason: choice.name,
      );
    }
  });

  test('stores how often, also after a restart and for a copy', () async {
    await services.database.write(fillSplit);
    await services.database.setTimesPerWeek({'push': 0, 'legs': 3, 'no': 5});
    await services.database.close();
    services = await servicesIn(folder);
    expect(
      {for (final it in (await read()).plans) it.plan.id: it.plan.timesPerWeek},
      {'push': 0, 'pull': 2, 'legs': 3},
    );
    expect(await setsOf(TrainedMuscle.chest), 0);
    expect(await setsOf(TrainedMuscle.glutes), 18);
  });

  test('refuses a number below 0 and then changes nothing', () async {
    await services.database.write(fillSplit);
    await expectLater(
      services.database.setTimesPerWeek({'push': 5, 'legs': -1}),
      throwsA(anything),
    );
    final push = await services.database.read.one(Plans.table, 'push');
    expect(push!.timesPerWeek, 2);
  });
}
