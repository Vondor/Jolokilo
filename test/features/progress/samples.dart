// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../../data/support.dart' show berlin;
import '../../support/services.dart';
import '../../workouts/support.dart' show Clock;

export '../../data/support.dart' show berlin;

/// Tuesday, 29 December 2026, in the evening.
final today = berlin('2026-12-29T17:42:00');

/// A made-up day: how long before [today], the weight in kilos, the
/// repetitions (or seconds).
typedef Session = (int daysAgo, double weight, int reps);

List<Session> _from88(List<Session> days) => [
  for (final (day, weight, reps) in days) (88 - day, weight, reps),
];

/// The histories of the approved pictures, from 2 October on.
final rising = _from88(const [
  (0, 85, 8), (5, 85, 8), (9, 87.5, 8), (16, 90, 7), (21, 90, 8), //
  (28, 92.5, 8), (33, 92.5, 8), (42, 95, 8), (47, 95, 8), (56, 97.5, 8),
  (63, 97.5, 8), (70, 100, 7), (77, 100, 8), (84, 100, 8), (88, 100, 8),
]);
final flat = _from88(const [
  (0, 80, 8), (4, 80, 7), (9, 80, 8), (14, 80, 8), (18, 82.5, 6), //
  (25, 80, 7), (30, 80, 8), (35, 80, 8), (42, 82.5, 6), (49, 80, 8),
  (56, 80, 7), (60, 80, 8), (67, 80, 8), (74, 82.5, 6), (81, 80, 7),
  (87, 80, 8),
]);
final falling = _from88(const [
  (0, 80, 8), (6, 80, 8), (13, 80, 9), (20, 82.5, 8), (28, 82.5, 8), //
  (35, 82.5, 8), (42, 82.5, 8), (49, 80, 8), (56, 80, 7), (63, 77.5, 7),
  (70, 77.5, 6), (77, 75, 7), (84, 75, 6), (86, 72.5, 6),
]);

/// Four sets each, as in picture 4.2: 60 sets in 15 workouts.
Future<void> train(
  Writer writer,
  String exercise,
  List<Session> sessions, {
  ExerciseKind kind = ExerciseKind.weightAndReps,
  int sets = 4,
  int position = 0,
  String prefix = '',
  String? plan,
}) async {
  for (final (index, (daysAgo, weight, reps)) in sessions.indexed) {
    final started = Moment(
      today.utc.subtract(Duration(days: daysAgo, hours: 1)),
      offsetMinutes: 60,
    );
    final id = '$prefix$exercise.$index';
    await writer.add(
      Workouts.table,
      Workout(
        id: id,
        planId: plan,
        folderId: null,
        planName: null,
        folderName: null,
        started: started,
        ended: started,
      ),
    );
    await writer.add(
      WorkoutExercises.table,
      WorkoutExercise(
        id: id,
        workoutId: id,
        exerciseId: exercise,
        exerciseName: exercise,
        kind: kind,
        position: position,
      ),
    );
    for (var set = 1; set <= sets; set++) {
      await writer.add(
        LoggedSets.table,
        LoggedSet(
          id: '$id.$set',
          workoutExerciseId: id,
          position: set,
          done: switch (kind) {
            ExerciseKind.weightAndReps => Effort(
              weightGrams: (weight * 1000).round(),
              reps: reps,
            ),
            ExerciseKind.reps => Effort(reps: reps),
            ExerciseKind.seconds => Effort(seconds: reps),
          },
          logged: started,
        ),
      );
    }
  }
}

/// The list of picture 4.1, and something the rules can't judge.
Future<void> fillAll(Writer writer) async {
  await train(writer, 'squat', rising);
  await train(writer, 'lat_pulldown', [
    for (var i = 0; i < 24; i++) (90 - 4 * i + 3, 60 + i ~/ 4 * 1.25, 9),
  ]);
  await train(writer, 'bench_press', flat);
  await train(writer, 'romanian_deadlift', falling);
  await train(writer, 'leg_curl', const [(9, 40, 10), (3, 40, 10)]);
  await train(writer, 'dips', [
    for (var i = 0; i < 24; i++) (90 - 4 * i + 4, 0, 16 - i ~/ 4),
  ], kind: ExerciseKind.reps);
  await writer.add(
    Exercises.table,
    const Exercise(
      id: 'own',
      ownName: 'Rowing machine by the window',
      kind: ExerciseKind.weightAndReps,
    ),
  );
  await train(writer, 'own', const [(50, 30, 12), (12, 35, 12), (5, 35, 11)]);
  await train(writer, 'plank', const [
    (420, 0, 40),
    (400, 0, 45),
    (200, 0, 50),
  ], kind: ExerciseKind.seconds);
}

Future<AppServices> openProgress(
  WidgetTester tester, {
  Future<void> Function(Writer writer) fill = fillAll,
}) => openServices(
  tester,
  now: Clock(today).call,
  fill: (writer) async {
    // The tabs are there once anything was made.
    await writer.add(
      Folders.table,
      const Folder(id: 'split', name: 'Split', position: 0, isCurrent: true),
    );
    await fill(writer);
  },
);
