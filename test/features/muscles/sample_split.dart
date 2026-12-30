// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';

const _own = {
  'press': [
    TrainedMuscle.chest,
    TrainedMuscle.frontShoulders,
    TrainedMuscle.sideShoulders,
    TrainedMuscle.triceps,
  ],
  'rowing': [
    TrainedMuscle.upperBack,
    TrainedMuscle.lats,
    TrainedMuscle.rearShoulders,
    TrainedMuscle.biceps,
    TrainedMuscle.forearms,
  ],
  'legs_all': [
    TrainedMuscle.frontThighs,
    TrainedMuscle.backThighs,
    TrainedMuscle.glutes,
  ],
  'gap': [TrainedMuscle.sideAbs, TrainedMuscle.calves],
};

/// Three exercises of the app's list. No basic movements, so nobody checks
/// them soon.
const notCheckedOnes = [
  'sit_up',
  'cable_hip_adduction',
  'seated_good_mornings',
];

/// The folder of pictures 3.1 and 3.2, made up: at twice a week every muscle
/// gets 10 sets, abs, inner thighs and lower back fewer, side abs and calves
/// none.
const pushPullLegs = {
  'push': ('Push', {'press': 5}),
  'pull': ('Pull', {'rowing': 5}),
  'legs': (
    'Legs',
    {
      'legs_all': 5,
      'sit_up': 3,
      'cable_hip_adduction': 2,
      'seated_good_mornings': 2,
    },
  ),
};

final _made = DateTime.utc(2026, 10);

Future<void> fillSplit(
  Writer writer, {
  Map<String, (String, Map<String, int>)> plans = pushPullLegs,
  Map<String, int> times = const {},
  int timesOfAll = 2,
  bool isCurrent = true,
  String folderName = 'Push Pull Legs',
}) async {
  for (final MapEntry(key: id, value: muscles) in _own.entries) {
    await writer.add(
      Exercises.table,
      Exercise(id: id, ownName: 'My $id', kind: ExerciseKind.weightAndReps),
    );
    for (final muscle in muscles) {
      await writer.add(
        MuscleUses.ofExercises,
        MuscleUse(id, muscle, MuscleRole.main),
      );
    }
  }
  await writer.add(
    Folders.table,
    Folder(id: 'ppl', name: folderName, position: 0, isCurrent: isCurrent),
  );
  await writer.add(
    Folders.table,
    const Folder(id: 'other', name: 'Holiday', position: 1),
  );
  for (final (position, MapEntry(key: id, value: (name, exercises)))
      in plans.entries.indexed) {
    await addPlan(
      writer,
      id,
      name,
      exercises,
      position: position,
      times: times[id] ?? timesOfAll,
    );
  }
}

/// Somebody who has thrown everything away; a new user sees the first page.
Future<void> fillOnlyBin(Writer writer) => writer.add(
  Folders.table,
  Folder(id: 'gone', name: 'Gone', position: 0, deletion: Deletion(_made)),
);

Future<void> addPlan(
  Writer writer,
  String id,
  String name,
  Map<String, int> exercises, {
  String? folder = 'ppl',
  int position = 0,
  int times = 1,
  DateTime? archived,
  Deletion? deletion,
}) async {
  await writer.add(
    Plans.table,
    Plan(
      id: id,
      folderId: folder,
      name: name,
      position: position,
      created: _made,
      timesPerWeek: times,
      archived: archived,
      deletion: deletion,
    ),
  );
  for (final (index, MapEntry(key: exercise, value: sets))
      in exercises.entries.indexed) {
    await writer.add(
      PlanExercises.table,
      PlanExercise(
        id: '$id$index',
        planId: id,
        exerciseId: exercise,
        position: index,
        sets: sets,
        target: const Effort(reps: 10),
        restSeconds: 90,
      ),
    );
  }
}
