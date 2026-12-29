// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:material_ui/material_ui.dart';

/// Made-up exercises and workouts.
const ownId = 'own-landmine';

Future<void> addOwn(
  Writer writer, {
  String id = ownId,
  String name = 'Garage press',
  ExerciseKind kind = ExerciseKind.weightAndReps,
}) async {
  await writer.add(
    Exercises.table,
    Exercise(id: id, ownName: name, kind: kind),
  );
  for (final (muscle, role) in [
    (TrainedMuscle.triceps, MuscleRole.helping),
    (TrainedMuscle.frontShoulders, MuscleRole.main),
    (TrainedMuscle.chest, MuscleRole.helping),
  ]) {
    await writer.add(MuscleUses.ofExercises, MuscleUse(id, muscle, role));
  }
}

/// One set as it is stored.
typedef SampleSet = ({
  int? grams,
  int? reps,
  int? seconds,
  bool warmup,
  bool? byUser,
  bool deleted,
});

SampleSet set(
  int? grams,
  int? reps, {
  int? seconds,
  bool warmup = false,
  bool? byUser,
  bool deleted = false,
}) => (
  grams: grams,
  reps: reps,
  seconds: seconds,
  warmup: warmup,
  byUser: byUser,
  deleted: deleted,
);

Future<void> addWorkout(
  Writer writer,
  String day,
  String exerciseId,
  List<SampleSet> sets, {
  ExerciseKind kind = ExerciseKind.weightAndReps,
  bool finished = true,
  bool deleted = false,
}) async {
  final start = DateTime.parse('${day}T17:00:00Z');
  Moment at(int minutes) =>
      Moment(start.add(Duration(minutes: minutes)), offsetMinutes: 60);
  final deletion = Deletion(start.add(const Duration(days: 1)));
  await writer.add(
    Workouts.table,
    Workout(
      id: 'w$day',
      planId: null,
      folderId: null,
      planName: 'Legs',
      folderName: null,
      started: at(0),
      ended: finished ? at(60) : null,
      deletion: deleted ? deletion : null,
    ),
  );
  await writer.add(
    WorkoutExercises.table,
    WorkoutExercise(
      id: 'e$day',
      workoutId: 'w$day',
      exerciseId: exerciseId,
      exerciseName: 'As it was called',
      kind: kind,
      position: 0,
    ),
  );
  for (final (index, it) in sets.indexed) {
    await writer.add(
      LoggedSets.table,
      LoggedSet(
        id: 's$day-$index',
        workoutExerciseId: 'e$day',
        position: index + 1,
        done: Effort(weightGrams: it.grams, reps: it.reps, seconds: it.seconds),
        logged: at(index + 1),
        isWarmup: it.warmup,
        warmupByUser: it.byUser,
        deletion: it.deleted ? deletion : null,
      ),
    );
  }
}

/// Scrolls the open page down until it finds something to tap.
Future<void> tapFirst(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}
