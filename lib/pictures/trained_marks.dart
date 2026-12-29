// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../domain/model/choices.dart';
import 'muscle.dart';

/// Stored muscles and roles as marks of the body picture. The areas have the
/// same names on both sides; neck and outer hips are not on the picture.
Map<Muscle, MuscleMark> marksOf(Map<TrainedMuscle, MuscleRole> muscles) => {
  for (final MapEntry(:key, :value) in muscles.entries)
    ?Muscle.values.asNameMap()[key.name]: switch (value) {
      MuscleRole.main => MuscleMark.main,
      MuscleRole.helping => MuscleMark.helping,
      MuscleRole.light => MuscleMark.light,
    },
};

/// The stored name of an area of the body picture.
TrainedMuscle trainedMuscleOf(Muscle muscle) =>
    TrainedMuscle.values.byName(muscle.name);
