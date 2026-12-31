// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';

import 'rules_before_goals.dart' as old;

void main() {
  test('as long as all sets have the same goal, every rule is as before', () {
    final random = Random(59);
    bool oneIn(int count) => random.nextInt(count) == 0;
    final from = <NumbersFrom, int>{};
    var warmups = 0;
    var pairs = 0;
    for (var round = 0; round < 60000; round++) {
      final kind = oneIn(5)
          ? ExerciseKind.values[1 + random.nextInt(2)]
          : ExerciseKind.weightAndReps;
      final usual = 20 + 5 * random.nextInt(20);
      Effort effort({bool isGoal = false}) => switch (kind) {
        ExerciseKind.weightAndReps => Effort(
          weightGrams: isGoal && oneIn(5)
              ? null
              : (usual * (oneIn(2) ? 1 : 0.3 + random.nextInt(9) / 10) * 1000)
                    .round(),
          reps: oneIn(2) ? 8 : 1 + random.nextInt(20),
        ),
        ExerciseKind.reps => Effort(reps: 8 + random.nextInt(5)),
        ExerciseKind.seconds => Effort(seconds: 30 + 5 * random.nextInt(5)),
      };
      final then = DateTime.utc(2026, 12, 24, 17);
      final now = DateTime.utc(2026, 12, 29, 17);
      WorkoutExercise exercise({required bool isPlanned}) => WorkoutExercise(
        id: 'we',
        workoutId: 'w',
        exerciseId: 'e',
        exerciseName: 'E',
        kind: kind,
        position: 0,
        planned: isPlanned
            ? PlannedCopy(
                sets: 1 + random.nextInt(5),
                target: effort(isGoal: true),
                restSeconds: 90,
                numbersChanged: oneIn(3)
                    ? null
                    : (oneIn(3) ? now : then).subtract(const Duration(days: 1)),
              )
            : null,
      );
      SetGoals? goalsOf(WorkoutExercise it) => switch (it.planned) {
        PlannedCopy(:final sets, :final target) => SetGoals.stored(
          sets,
          target,
          const [],
        ),
        null => null,
      };
      List<LoggedSet> logged(
        int count,
        DateTime at,
        List<bool> Function(List<LoggedSet> sets) warmups,
      ) {
        List<LoggedSet> sets(List<LoggedSet?> before, List<bool> marks) => [
          for (final (index, isWarmup) in marks.indexed)
            LoggedSet(
              id: '$at $index',
              workoutExerciseId: 'we',
              position: index + 1,
              done: before[index]?.done ?? effort(),
              logged: Moment(at, offsetMinutes: 60),
              isWarmup: isWarmup,
              warmupByUser: before[index] == null
                  ? (oneIn(8) ? random.nextBool() : null)
                  : before[index]!.warmupByUser,
            ),
        ];
        final first = sets(List.filled(count, null), List.filled(count, false));
        return sets(first, warmups(first));
      }

      LastTime? lastTime;
      if (!oneIn(5)) {
        final before = exercise(isPlanned: !oneIn(5));
        final sets = logged(
          1 + random.nextInt(6),
          then,
          (it) => warmupsOf(
            it,
            exercise: before,
            goals: goalsOf(before),
            lastTime: null,
            isFinished: true,
          ),
        );
        lastTime = LastTime(
          Workout(
            id: 'then',
            planId: null,
            folderId: null,
            planName: null,
            folderName: null,
            started: Moment(then, offsetMinutes: 60),
          ),
          before,
          sets,
          goals: goalsOf(before),
          isElsewhere: oneIn(4),
        );
        if (lastTime.sets.isEmpty) lastTime = null;
      }
      final today = exercise(isPlanned: !oneIn(6));
      final isFinished = random.nextBool();
      late List<LoggedSet> unmarked;
      late List<bool> marks;
      final sets = logged(random.nextInt(7), now, (it) {
        unmarked = it;
        return marks = warmupsOf(
          it,
          exercise: today,
          goals: goalsOf(today),
          lastTime: lastTime,
          isFinished: isFinished,
        );
      });
      expect(
        marks,
        old
            .oldAnswers(today, unmarked, lastTime, isFinished: isFinished)
            .warmups,
      );
      final view = ExerciseView(
        today,
        muscles: const [],
        allSets: sets,
        lastTime: lastTime,
        goals: goalsOf(today),
      );
      final before = old.oldAnswers(
        today,
        sets,
        lastTime,
        isFinished: isFinished,
      );
      String show(Effort it) => '${it.weightGrams} ${it.reps} ${it.seconds}';
      expect(show(view.next.numbers), show(before.numbers));
      expect(view.next.from, before.from);
      expect(
        [for (final it in view.sets) it.lastTime?.id],
        [
          for (final it in old.pairWithLastTime(
            sets,
            view.lastTime?.allSets ?? const [],
          ))
            it?.id,
        ],
      );
      for (var number = 1; number < 8; number++) {
        expect(
          view.lastTimeAt(number),
          view.lastTime?.sets.elementAtOrNull(number - 1)?.done,
        );
      }
      from[view.next.from] = (from[view.next.from] ?? 0) + 1;
      warmups += marks.where((it) => it).length;
      pairs += view.sets.where((it) => it.lastTime != null).length;
    }
    // It has seen every case.
    expect(from.keys, unorderedEquals(NumbersFrom.values));
    expect(from.values.reduce(min), greaterThan(200), reason: '$from');
    expect(warmups, greaterThan(5000));
    expect(pairs, greaterThan(20000));
  });
}
