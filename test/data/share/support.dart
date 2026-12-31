// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';

const sampleKinds = {
  'bench_press': ExerciseKind.weightAndReps,
  'squat': ExerciseKind.weightAndReps,
  'pull_up': ExerciseKind.reps,
  'plank': ExerciseKind.seconds,
};

/// All of it, to compare.
List<String> textOf(SharedPlans plans) => [
  if (plans.folder case final it?) 'folder $it',
  for (final plan in plans.plans) ...[
    'plan ${plan.name}',
    for (final it in plan.exercises)
      '  ${switch (it.exercise) {
            ListedShared(:final key) => key,
            OwnShared(:final name, :final kind, :final muscles) => 'own $name ${kind.stored} ${[for (final muscle in TrainedMuscle.values)
              if (muscles[muscle] case final role?) '${muscle.stored}:${role.stored}']}',
          }}, rest ${it.restSeconds}: '
          '${it.goals.each.map((it) => '${it.weightGrams} ${it.reps} ${it.seconds}').join(' | ')}',
  ],
];

/// A folder or a single plan with anything a user can enter.
SharedPlans randomPlans(
  Random random, {
  Map<String, ExerciseKind> kinds = sampleKinds,
}) {
  T any<T>(List<T> some) => some[random.nextInt(some.length)];
  const names = [
    'Push',
    'Pull 💪',
    'Beine "schwer"',
    r'\"}',
    'Łydki',
    'A/B: 5×5',
    '👩‍👩‍👧', //
  ];
  final own = [
    for (var i = 0; i < 3; i++)
      OwnShared(
        name: '${any(names)} $i',
        kind: any(ExerciseKind.values),
        muscles: {
          for (final muscle in TrainedMuscle.values)
            if (random.nextInt(4) == 0) muscle: any(MuscleRole.values),
        },
      ),
  ];
  Effort goal(ExerciseKind kind) => switch (kind) {
    ExerciseKind.weightAndReps => Effort(
      weightGrams: any([null, 0, 1250, 80000, 999000]),
      reps: any([1, 8, 12, 9999]),
    ),
    ExerciseKind.reps => Effort(reps: any([1, 8, 9999])),
    ExerciseKind.seconds => Effort(seconds: any([1, 30, 9999])),
  };
  SharedPlan plan(int least) => SharedPlan(any(names), [
    for (var i = least + random.nextInt(5); i > 0; i--)
      () {
        final (exercise, kind) = random.nextInt(3) == 0
            ? switch (any(own)) {
                final it => (it as ExerciseShared, it.kind),
              }
            : switch (any([...kinds.entries])) {
                MapEntry(:final key, :final value) => (
                  ListedShared(key),
                  value,
                ),
              };
        final sets = 1 + random.nextInt(random.nextInt(9) == 0 ? 99 : 5);
        final same = goal(kind);
        return SharedExercise(
          exercise,
          goals: SetGoals.each([
            for (var i = 0; i < sets; i++)
              random.nextBool() ? same : goal(kind),
          ]),
          restSeconds: any([0, 60, 95, 3600]),
        );
      }(),
  ]);
  return random.nextBool()
      ? SharedPlans(plans: [plan(1)])
      : SharedPlans(
          folder: any(names),
          plans: [plan(1), for (var i = random.nextInt(4); i > 0; i--) plan(0)],
        );
}
