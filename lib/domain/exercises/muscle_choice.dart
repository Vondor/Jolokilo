// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';

/// What one more tap on a muscle makes of it: main, helping, light, nothing.
MuscleRole? roleAfterTap(MuscleRole? role) => switch (role) {
  null => MuscleRole.main,
  MuscleRole.main => MuscleRole.helping,
  MuscleRole.helping => MuscleRole.light,
  MuscleRole.light => null,
};

/// The parts of the body people look for an exercise by. Together they have
/// every muscle there is, each once.
enum BodyPartGroup {
  chest([TrainedMuscle.chest]),
  back([TrainedMuscle.upperBack, TrainedMuscle.lats, TrainedMuscle.lowerBack]),
  legs([
    TrainedMuscle.frontThighs,
    TrainedMuscle.backThighs,
    TrainedMuscle.innerThighs,
    TrainedMuscle.glutes,
    TrainedMuscle.calves,
    TrainedMuscle.outerHips,
  ]),
  arms([TrainedMuscle.biceps, TrainedMuscle.triceps, TrainedMuscle.forearms]),
  shoulders([
    TrainedMuscle.frontShoulders,
    TrainedMuscle.sideShoulders,
    TrainedMuscle.rearShoulders,
    TrainedMuscle.neck,
  ]),
  belly([TrainedMuscle.abs, TrainedMuscle.sideAbs]);

  const BodyPartGroup(this.muscles);

  final List<TrainedMuscle> muscles;
}
