// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';
import '../model/records.dart';

/// The plans "New plan" can make (1.2). Their exercises are basic movements a
/// beginner finds in any gym, and one exercise for the side abs, which no
/// basic movement trains. Together they train every area of the body picture.
///
/// Sets, repetitions and rest are our own choice within what studies support:
/// `docs/RESEARCH.md`, "Starter plans".
enum StarterChoice {
  fullBody([StarterPlan.fullBody]),
  upperLower([StarterPlan.upperBody, StarterPlan.lowerBody]),
  pushPullLegs([StarterPlan.push, StarterPlan.pull, StarterPlan.legs]);

  const StarterChoice(this.plans);

  final List<StarterPlan> plans;
}

enum StarterPlan {
  fullBody([
    StarterExercise.large('squat'),
    StarterExercise.large('bench_press'),
    StarterExercise.large('lat_pulldown'),
    StarterExercise.small('leg_curl', sets: 2),
    StarterExercise.small('side_raise', sets: 2),
    StarterExercise.small('biceps_curl', sets: 2),
    StarterExercise.small('calf_raise', sets: 2),
    StarterExercise.small('crunch', sets: 2),
    StarterExercise.small(_sideAbs, sets: 2),
  ]),
  upperBody([
    StarterExercise.large('bench_press'),
    StarterExercise.large('row'),
    StarterExercise.large('overhead_press'),
    StarterExercise.large('lat_pulldown'),
    StarterExercise.small('side_raise'),
    StarterExercise.small('biceps_curl'),
    StarterExercise.small('triceps_pushdown'),
  ]),
  lowerBody(_legs),
  push([
    StarterExercise.large('bench_press'),
    StarterExercise.large('incline_press'),
    StarterExercise.large('overhead_press'),
    StarterExercise.small('side_raise'),
    StarterExercise.small('triceps_pushdown'),
  ]),
  pull([
    StarterExercise.large('lat_pulldown'),
    StarterExercise.large('row'),
    StarterExercise.small('back_extension'),
    StarterExercise.small('reverse_fly'),
    StarterExercise.small('biceps_curl'),
  ]),
  legs(_legs);

  const StarterPlan(this.exercises);

  final List<StarterExercise> exercises;

  /// The one exercise that is no basic movement. Its name is the same in all
  /// languages of the app.
  static const _sideAbs = 'russian_twist';

  static const _legs = [
    StarterExercise.large('squat'),
    StarterExercise.large('leg_press'),
    StarterExercise.small('leg_curl'),
    StarterExercise.small('calf_raise'),
    StarterExercise.small('crunch'),
    StarterExercise.small(_sideAbs),
  ];
}

final class StarterExercise {
  /// Moves several joints and a lot of weight.
  const StarterExercise.large(this.id) : sets = 3, reps = 10, restSeconds = 120;

  const StarterExercise.small(this.id, {this.sets = 3})
    : reps = 12,
      restSeconds = 60;

  final String id;
  final int sets;
  final int reps;
  final int restSeconds;

  /// Without a weight: only the user knows it.
  Effort get target => Effort(reps: reps);
}

/// What an exercise the user adds to a plan starts with; our own choice.
({int sets, Effort target, int restSeconds}) firstNumbers(ExerciseKind kind) =>
    (
      sets: 3,
      target: switch (kind) {
        ExerciseKind.weightAndReps ||
        ExerciseKind.reps => const Effort(reps: 10),
        ExerciseKind.seconds => const Effort(seconds: 30),
      },
      restSeconds: 120,
    );
