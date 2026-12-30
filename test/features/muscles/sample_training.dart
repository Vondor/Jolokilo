// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

import 'sample_split.dart';

/// 29 Dec 2026, 18:00 in Berlin.
final tuesday = Moment(DateTime.utc(2026, 12, 29, 17), offsetMinutes: 60);

Moment daysBefore(int days, {Moment? from}) {
  final now = from ?? tuesday;
  return Moment(
    now.utc.subtract(Duration(days: days, hours: 1)),
    offsetMinutes: now.offsetMinutes,
  );
}

/// The folder of [fillSplit] with real movements for "Push".
const trainedPlans = {
  'push': ('Push', {'bench_press': 4, 'incline_press': 3, 'overhead_press': 3}),
  'pull': ('Pull', {'rowing': 5}),
  'legs': ('Legs', {'legs_all': 5, 'sit_up': 3}),
};

const push = {'bench_press': 4, 'incline_press': 3, 'overhead_press': 3};

/// Pictures 3.3 and 3.4: in the last 7 days Push twice, Pull and Legs once,
/// and 14 sets for the chest in this week and in some of the seven before.
Future<void> fillTraining(Writer writer) async {
  await fillSplit(writer, plans: trainedPlans);
  await logWorkout(writer, daysBefore(1), push, plan: 'push');
  await logWorkout(writer, daysBefore(3), {'legs_all': 5}, plan: 'legs');
  await logWorkout(writer, daysBefore(4), {'rowing': 5}, plan: 'pull');
  await logWorkout(writer, daysBefore(5), push, plan: 'push');
  for (final (days, bench, incline) in [
    (8, 8, 6),
    (15, 4, 3),
    (22, 8, 6),
    (29, 8, 3),
    (43, 5, 3),
    (50, 16, 6),
  ]) {
    await logWorkout(writer, daysBefore(days), {
      'bench_press': bench,
      'incline_press': incline,
    });
  }
}

/// Yesterday only the neck and the outer hips were trained, and the chest was
/// used lightly.
Future<void> fillOthers(Writer writer) async {
  await writer.add(
    Exercises.table,
    const Exercise(id: 'others', ownName: 'My others', kind: ExerciseKind.reps),
  );
  for (final (muscle, role) in [
    (TrainedMuscle.neck, MuscleRole.main),
    (TrainedMuscle.outerHips, MuscleRole.main),
    (TrainedMuscle.chest, MuscleRole.light),
  ]) {
    await writer.add(MuscleUses.ofExercises, MuscleUse('others', muscle, role));
  }
  await logWorkout(writer, daysBefore(1), {'others': 3});
}

/// One workout as `WorkoutService` stores it: [exercises] with their number of
/// sets, and with copies of the muscles they have now.
Future<String> logWorkout(
  Writer writer,
  Moment started,
  Map<String, int> exercises, {
  String? plan,
  bool isRunning = false,
  int warmups = 0,
  Deletion? deletion,
}) async {
  final id = 'w${started.utc.millisecondsSinceEpoch}';
  await writer.add(
    Workouts.table,
    Workout(
      id: id,
      planId: plan,
      folderId: null,
      planName: plan,
      folderName: null,
      started: started,
      ended: isRunning ? null : started,
      deletion: deletion,
    ),
  );
  for (final (index, MapEntry(key: exercise, value: sets))
      in exercises.entries.indexed) {
    final known = (await writer.one(Exercises.table, exercise))!;
    final part = '$id $index';
    await writer.add(
      WorkoutExercises.table,
      WorkoutExercise(
        id: part,
        workoutId: id,
        exerciseId: exercise,
        exerciseName: known.ownName ?? exercise,
        kind: known.kind,
        position: index,
      ),
    );
    for (final use in await writer.all(
      MuscleUses.ofExercises,
      where: [
        {'exercise_id': exercise},
      ],
    )) {
      await writer.add(
        MuscleUses.ofWorkouts,
        MuscleUse(part, use.muscle, use.role),
      );
    }
    for (var i = 0; i < warmups + sets; i++) {
      await writer.add(
        LoggedSets.table,
        LoggedSet(
          id: '$part $i',
          workoutExerciseId: part,
          position: i + 1,
          done: const Effort(weightGrams: 50000, reps: 10),
          logged: started,
          isWarmup: i < warmups,
        ),
      );
    }
  }
  return id;
}
