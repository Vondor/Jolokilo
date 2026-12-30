// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/judging.dart';

import 'made_up_people.dart';

ExerciseWorkout _with(
  List<LoggedSet> sets, {
  bool isRunning = false,
  bool isInBin = false,
}) {
  final Workout(:id, :started, :ended) = workoutOn(1, const []).workout;
  return ExerciseWorkout(
    Workout(
      id: id,
      planId: null,
      folderId: null,
      planName: null,
      folderName: null,
      started: started,
      ended: isRunning ? null : ended,
      deletion: isInBin ? Deletion(DateTime.utc(2026)) : null,
    ),
    kind: ExerciseKind.weightAndReps,
    sets: sets,
  );
}

LoggedSet _set(
  Effort done, {
  bool isWarmup = false,
  bool? byUser,
  bool isInBin = false,
}) => LoggedSet(
  id: '$done',
  workoutExerciseId: 'e',
  position: 1,
  done: done,
  logged: onDay(1),
  isWarmup: isWarmup,
  warmupByUser: byUser,
  deletion: isInBin ? Deletion(DateTime.utc(2026)) : null,
);

void main() {
  test('the estimated maximum has one formula, up to 10 repetitions', () {
    expect(estimatedMaxGrams(kilos(85, 8)), closeTo(107667, 1));
    expect(estimatedMaxGrams(kilos(100, 8)), closeTo(126667, 1));
    expect(estimatedMaxGrams(kilos(100, 1)), 100000);
    expect(estimatedMaxGrams(kilos(60, 10)), 80000);
    expect(estimatedMaxGrams(kilos(60, 11)), isNull);
    expect(estimatedMaxGrams(kilos(0, 8)), isNull);
    expect(estimatedMaxGrams(const Effort(reps: 8)), isNull);
    expect(estimatedMaxGrams(const Effort(seconds: 60)), isNull);
  });

  test('warm-ups, removed sets, the bin and running workouts do not count', () {
    WorkoutValue? only(ExerciseWorkout it) =>
        valuesOf([it], now: onDay(9)).singleOrNull;
    final good = _set(kilos(80, 8));
    expect(
      only(
        _with([
          _set(kilos(100, 5), isWarmup: true),
          _set(kilos(101, 5), byUser: true),
          _set(kilos(102, 5), isInBin: true),
          good,
        ]),
      )!.best.weightGrams,
      80000,
    );
    expect(
      only(_with([_set(kilos(90, 5), isWarmup: true, byUser: false)])),
      isNotNull,
    );
    expect(only(_with([_set(kilos(90, 5), isWarmup: true)])), isNull);
    expect(only(_with([good], isRunning: true)), isNull);
    expect(only(_with([good], isInBin: true)), isNull);
  });

  test('the highest estimate need not come from the heaviest set', () {
    final value = valuesOf([
      workoutOn(1, [kilos(80, 10), kilos(85, 5)]),
    ], now: onDay(9)).single;
    expect(value.best.weightGrams, 85000);
    expect(value.estimatedMax, closeTo(106667, 1));
  });

  test('a tired last set does not make a long exercise a short one', () {
    final value = valuesOf([
      workoutOn(1, [kilos(40, 12), kilos(40, 12), kilos(40, 10)]),
    ], now: onDay(9)).single;
    expect(value.estimatedMax, isNull);
  });

  test('sorts by time, and leaves out the future and the old kind', () {
    final values = valuesOf([
      workoutOn(5, [kilos(3, 3)]),
      workoutOn(4, [kilos(2, 3)]),
      workoutOn(500, [kilos(9, 3)]),
      workoutOn(3, [const Effort(reps: 9)], kind: ExerciseKind.reps),
      workoutOn(4, [kilos(1, 3)], hour: 6),
    ], now: onDay(9));
    expect([for (final it in values) it.best.weightGrams], [1000, 2000, 3000]);
  });

  test('which numbers are compared', () {
    List<Measure> of(List<int> reps, {double weight = 50}) => measuresFor(
      valuesOf([
        for (final (day, it) in reps.indexed)
          workoutOn(day, [kilos(weight, it)]),
      ], now: onDay(99)),
    );
    expect(of([8, 8, 8]), [Measure.estimatedMax]);
    expect(of([5, 15, 5, 15, 5, 15]), [Measure.estimatedMax]);
    expect(of([15, 15, 15]), [Measure.weight, Measure.reps]);
    expect(of([8, 8], weight: 0), [Measure.weight, Measure.reps]);
    // Changed from short to long sets: the old ones no longer lead.
    expect(of([8, 8, 8, 8, 8, 8, 15, 15, 15, 15]), [
      Measure.weight,
      Measure.reps,
    ]);
  });
}
