// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/questions.dart';
import 'package:jolokilo/domain/progress/test_result.dart';

import 'samples.dart';

/// A plan with one exercise in it, "Push bench_press".
Future<void> addPlan(
  Writer writer,
  String name, {
  String exercise = 'bench_press',
  int sets = 4,
  Effort target = const Effort(weightGrams: 80000, reps: 8),
  int position = 0,
  bool isNew = true,
}) async {
  if (isNew) {
    await writer.add(
      Plans.table,
      Plan(
        id: name,
        folderId: 'split',
        name: name,
        position: 0,
        created: today.utc.subtract(const Duration(days: 200)),
      ),
    );
  }
  await writer.add(
    PlanExercises.table,
    PlanExercise(
      id: '$name $exercise${isNew ? '' : ' again'}',
      planId: name,
      exerciseId: exercise,
      position: position,
      sets: sets,
      target: target,
      restSeconds: 120,
    ),
  );
}

/// A test of the plan "Push" that began so many days ago, as if
/// `TestStore.start` had made it.
Future<void> addTest(
  Writer writer, {
  required int daysAgo,
  String exercise = 'bench_press',
  String? place = 'Push bench_press',
  ProgressChange change = ProgressChange.moreSets,
  int setsBefore = 4,
  int setsAfter = 5,
  Effort before = const Effort(weightGrams: 80000, reps: 8),
  Effort? after,
}) async {
  final started = daysBefore(daysAgo);
  await writer.add(
    ProgressTests.table,
    ProgressTest(
      id: 'test $exercise $place',
      exerciseId: exercise,
      planExerciseId: place,
      change: change.stored,
      setsBefore: setsBefore,
      before: before,
      setsAfter: setsAfter,
      after: after ?? before,
      started: started,
      endsDay: endOfTest(started.day),
    ),
  );
}

Moment daysBefore(int days) =>
    Moment(today.utc.subtract(Duration(days: days)), offsetMinutes: 60);

/// Sixteen weeks: eight that stand still with four sets, and eight of a test
/// with [sets] sets whose results go to [to] kilos.
Future<void> trainAroundTest(
  Writer writer, {
  double to = 90,
  int sets = 5,
  int pause = 0,
}) async {
  await train(writer, 'bench_press', [
    for (var i = 0; i < 16; i++) (112 - i * 7 ~/ 2, 80, 8 - i % 3 ~/ 2),
  ]);
  await train(
    writer,
    'bench_press',
    [
      for (var i = 1; i <= 16; i++)
        if (56 - i * 7 ~/ 2 case final day when day >= pause)
          (
            day,
            80 + ((to - 80) * (i < 8 ? i / 8 : 1) / 2.5).round() * 2.5,
            8 - i % 3 ~/ 2,
          ),
    ],
    sets: sets,
    prefix: 'test ',
  );
}
