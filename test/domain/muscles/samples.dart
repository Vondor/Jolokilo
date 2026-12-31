// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Short ways to write down made-up plans and workouts.
library;

import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';
import 'package:jolokilo/domain/plans/plan_content.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';

const asMain = MuscleRole.main;
const asHelping = MuscleRole.helping;
const asLight = MuscleRole.light;

final aDeletion = Deletion(DateTime.utc(2026, 12, 20));

KnownExercise known(
  String id,
  Map<TrainedMuscle, MuscleRole> muscles, {
  CheckState check = CheckState.checked,
}) => KnownExercise(
  id: id,
  names: {'en': 'The $id', 'de': 'Das $id'},
  kind: ExerciseKind.reps,
  muscles: muscles,
  checkState: check,
);

final bench = known('bench', {
  TrainedMuscle.chest: asMain,
  TrainedMuscle.triceps: asHelping,
  TrainedMuscle.frontShoulders: asHelping,
});
final incline = known('incline', {
  TrainedMuscle.chest: asMain,
  TrainedMuscle.frontShoulders: asHelping,
}, check: CheckState.notChecked);
final squat = known('squat', {
  TrainedMuscle.frontThighs: asMain,
  TrainedMuscle.lowerBack: asHelping,
  TrainedMuscle.calves: asLight,
}, check: CheckState.guess);
final ownCurl = KnownExercise.own(
  id: 'own',
  name: 'My curl',
  kind: ExerciseKind.reps,
  muscles: const {TrainedMuscle.biceps: asMain, TrainedMuscle.neck: asMain},
);

const folder = Folder(id: 'f', name: 'Split', position: 0, isCurrent: true);

PlanContent plan(
  String id,
  List<(KnownExercise, int sets)> exercises, {
  int times = 1,
  String? folderId = 'f',
  bool isArchived = false,
  bool isDeleted = false,
}) => PlanContent(
  Plan(
    id: id,
    folderId: folderId,
    name: id,
    position: 0,
    created: DateTime.utc(2026),
    timesPerWeek: times,
    archived: isArchived ? DateTime.utc(2026, 2) : null,
    deletion: isDeleted ? aDeletion : null,
  ),
  [
    for (final (index, (exercise, sets)) in exercises.indexed)
      PlannedExercise(
        PlanExercise(
          id: '$id $index',
          planId: id,
          exerciseId: exercise.id,
          position: index,
          sets: sets,
          target: const Effort(reps: 10),
          restSeconds: 60,
        ),
        exercise,
        goals: SetGoals.same(sets, const Effort(reps: 10)),
      ),
  ],
);

/// Noon in Berlin on this day.
Moment noon(String day) =>
    Moment(DateTime.parse('${day}T11:00:00Z'), offsetMinutes: 60);

LoggedSet logged({
  bool isWarmup = false,
  bool? warmupByUser,
  bool isDeleted = false,
}) => LoggedSet(
  id: 's',
  workoutExerciseId: 'we',
  position: 1,
  done: const Effort(reps: 10),
  logged: noon('2026-12-29'),
  isWarmup: isWarmup,
  warmupByUser: warmupByUser,
  deletion: isDeleted ? aDeletion : null,
);

/// An exercise as a workout has it. [muscles] are the copies, those of [it]
/// unless they are given; [now] is the exercise as it is today.
TrainedExercise done(
  KnownExercise it,
  List<LoggedSet> sets, {
  Map<TrainedMuscle, MuscleRole>? muscles,
  KnownExercise? now,
  bool isErased = false,
  bool hasLink = true,
  String? name,
}) => TrainedExercise(
  WorkoutExercise(
    id: 'we',
    workoutId: 'w',
    exerciseId: hasLink ? it.id : null,
    exerciseName: name ?? it.nameIn('de'),
    kind: it.kind,
    position: 0,
  ),
  muscles: [
    for (final MapEntry(:key, :value) in (muscles ?? it.muscles).entries)
      MuscleUse('we', key, value),
  ],
  sets: sets,
  known: isErased ? null : now ?? it,
);

List<LoggedSet> sets(int count) => [for (var i = 0; i < count; i++) logged()];

int _ids = 0;

TrainedWorkout workout(
  Moment started,
  List<TrainedExercise> exercises, {
  String? planId,
  bool isDeleted = false,
  bool isRunning = false,
}) => TrainedWorkout(
  Workout(
    id: 'w${_ids++}',
    planId: planId,
    folderId: null,
    planName: null,
    folderName: null,
    started: started,
    ended: isRunning ? null : started,
    deletion: isDeleted ? aDeletion : null,
  ),
  exercises,
);
