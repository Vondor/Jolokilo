// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

/// The folders and plans of picture 1.4 and N7, made up.
const _folders = {
  'ppl': ('Push Pull Legs', true),
  'home': ('Home, no machines', false),
  'holiday': ('Holiday', false),
};

/// Folder, name and the sets of each exercise.
const _plans = {
  'push': ('ppl', 'Push', [4, 3, 3, 3, 3]),
  'pull': ('ppl', 'Pull', [4, 4, 3, 3]),
  'legs': ('ppl', 'Legs', [4, 3, 3, 3, 3]),
  'upper': ('home', 'Upper body', [3, 3, 3, 3, 3]),
  'lower': ('home', 'Lower body', [4, 3, 3, 3]),
  'hotel': ('holiday', 'Hotel room', [3, 3]),
};

/// Name and the day it was last done.
const _archive = {
  'cut': ('Summer cut', '2026-08-30'),
  'heavy': ('Heavy legs', '2026-04-12'),
  'winter1': ('Upper body, winter', '2026-02-28'),
  'winter2': ('Lower body, winter', '2026-02-26'),
  'arms': ('Arms and shoulders', '2025-11-09'),
  'fives': ('5 × 5', '2025-06-21'),
  'gym': ('Hotel gym', '2024-08-03'),
  'pull_old': ('Pull, old', '2024-03-17'),
  'push_old': ('Push, old', '2024-03-15'),
  'no_weights': ('Home, no weights', '2023-05-02'),
  'machines': ('Machines only', '2022-01-11'),
  'back': ('Back and chest', '2021-10-06'),
  'three': ('Three days a week', '2020-02-14'),
  'first': ('My first plan', '2019-11-08'),
};

DateTime noonOn(String day) => DateTime.parse('${day}T12:00:00Z');

/// Fills a new database with them. With [longNames] every name is as long as
/// people write them, with words that hardly fit on a small phone.
Future<void> fillPlans(Writer writer, {bool longNames = false}) async {
  final exercises = [
    for (final it in await writer.all(Exercises.table, orderBy: 'id', limit: 5))
      it.id,
  ];
  var position = 0;
  for (final MapEntry(key: id, value: (name, current)) in _folders.entries) {
    await writer.add(
      Folders.table,
      Folder(
        id: id,
        name: longNames
            ? '$name, Ganzkörpertraining Fitnessstudio Winterhalbjahr'
            : name,
        position: position++,
        isCurrent: current,
      ),
    );
  }

  Future<void> addPlan(Plan plan, List<int> sets) async {
    await writer.add(Plans.table, plan);
    for (final (index, count) in sets.indexed) {
      await writer.add(
        PlanExercises.table,
        PlanExercise(
          id: '${plan.id}$index',
          planId: plan.id,
          exerciseId: exercises[index],
          position: index,
          sets: count,
          target: Effort(weightGrams: 2500 * (index + 1), reps: 8 + index),
          restSeconds: 60 + index,
          weightInAllPlans: index.isOdd,
          numbersChanged: index == 0 ? noonOn('2026-12-01') : null,
        ),
      );
    }
  }

  for (final MapEntry(key: id, value: (folder, name, sets)) in _plans.entries) {
    await addPlan(
      Plan(
        id: id,
        folderId: folder,
        name: longNames
            ? '$name, Oberkörperkräftigung mit Schulterdrücken am Morgen'
            : name,
        position: position++,
        created: noonOn('2026-10-01'),
        timesPerWeek: 2,
      ),
      sets,
    );
  }
  for (final MapEntry(key: id, value: (name, day)) in _archive.entries) {
    await addPlan(
      Plan(
        id: id,
        folderId: 'holiday',
        name: longNames ? '$name, Oberkörperkräftigung' : name,
        position: position++,
        created: noonOn('2019-03-01'),
        archived: noonOn('2026-09-01'),
      ),
      const [3, 3],
    );
    final start = Moment(noonOn(day), offsetMinutes: 60);
    await writer.add(
      Workouts.table,
      Workout(
        id: 'w_$id',
        planId: id,
        folderId: 'holiday',
        planName: name,
        folderName: 'Holiday',
        started: start,
        ended: start,
      ),
    );
    await writer.add(
      WorkoutExercises.table,
      WorkoutExercise(
        id: 'e_$id',
        workoutId: 'w_$id',
        exerciseId: null,
        exerciseName: 'Squat',
        kind: ExerciseKind.weightAndReps,
        position: 0,
      ),
    );
    await writer.add(
      LoggedSets.table,
      LoggedSet(
        id: 's_$id',
        workoutExerciseId: 'e_$id',
        position: 1,
        done: const Effort(weightGrams: 60000, reps: 8),
        logged: start,
      ),
    );
  }
}
