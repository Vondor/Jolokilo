// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';

final _made = DateTime.utc(2026, 10);

/// Made-up plans: "Push" as in the pictures 1.5, 1.7 and 1.8, "Full body" with
/// two of its exercises, an old one in the archive, an empty one, and one with
/// every kind of exercise and an own one with a long name.
Future<void> fillEditorPlans(Writer writer) async {
  await writer.add(
    Exercises.table,
    const Exercise(
      id: 'own',
      ownName: 'Einarmiges Schrägbankkurzhantelrudern an der Wand, langsam',
      kind: ExerciseKind.weightAndReps,
    ),
  );
  await writer.add(
    MuscleUses.ofExercises,
    const MuscleUse('own', TrainedMuscle.neck, MuscleRole.main),
  );
  await writer.add(
    Folders.table,
    const Folder(id: 'split', name: 'My split', position: 0, isCurrent: true),
  );
  for (final (position, (id, name, folder)) in const [
    ('push', 'Push', 'split'),
    ('full', 'Full body', 'split'),
    ('old', 'Old push', 'split'),
    ('empty', 'Nothing in it', null),
    ('kinds', 'Oberkörperkräftigung mit Schulterdrücken am Morgen', null),
  ].indexed) {
    await writer.add(
      Plans.table,
      Plan(
        id: id,
        folderId: folder,
        name: name,
        position: position,
        created: _made,
        archived: id == 'old' ? _made : null,
      ),
    );
  }
  Future<void> add(
    String plan,
    List<(String, int, Effort, int)> exercises,
  ) async {
    for (final (position, (id, sets, target, rest)) in exercises.indexed) {
      await writer.add(
        PlanExercises.table,
        PlanExercise(
          id: '${plan}_$id',
          planId: plan,
          exerciseId: id,
          position: position,
          sets: sets,
          target: target,
          restSeconds: rest,
        ),
      );
    }
  }

  await add('push', const [
    ('bench_press', 4, Effort(weightGrams: 80000, reps: 8), 120),
    ('incline_press', 3, Effort(weightGrams: 60000, reps: 10), 120),
    ('overhead_press', 3, Effort(weightGrams: 45000, reps: 8), 120),
    ('side_raise', 3, Effort(weightGrams: 10000, reps: 12), 60),
    ('triceps_pushdown', 3, Effort(weightGrams: 30000, reps: 12), 60),
  ]);
  await add('full', const [
    ('squat', 3, Effort(weightGrams: 100000, reps: 8), 180),
    ('bench_press', 3, Effort(weightGrams: 70000, reps: 10), 120),
    ('side_raise', 2, Effort(reps: 12), 60),
  ]);
  await add('old', const [
    ('bench_press', 3, Effort(weightGrams: 50000, reps: 10), 120),
  ]);
  await add('kinds', const [
    ('own', 12, Effort(weightGrams: 102500, reps: 12), 210),
    ('pull_up', 3, Effort(reps: 8), 90),
    ('plank', 3, Effort(seconds: 45), 0),
  ]);
}

/// Gives some exercises of [fillEditorPlans] a goal for each set.
Future<void> fillDifferentSets(Writer writer) async {
  Effort kilos(double kilos, int reps) =>
      Effort(weightGrams: (kilos * 1000).round(), reps: reps);
  for (final MapEntry(key: id, value: goals) in {
    'push_bench_press': [
      kilos(60, 12),
      kilos(70, 10),
      kilos(80, 8),
      kilos(70, 10),
    ],
    'push_incline_press': [kilos(60, 10), kilos(60, 8), kilos(60, 6)],
    'push_overhead_press': [kilos(40, 8), kilos(42.5, 8), kilos(45, 8)],
    'kinds_own': [for (var i = 0; i < 12; i++) kilos(80 + i * 2.5, 20 - i)],
    'kinds_pull_up': const [Effort(reps: 10), Effort(reps: 8), Effort(reps: 6)],
    'kinds_plank': const [
      Effort(seconds: 60),
      Effort(seconds: 45),
      Effort(seconds: 30),
    ],
  }.entries) {
    await writer.setGoals(id, SetGoals.each(goals));
  }
}
