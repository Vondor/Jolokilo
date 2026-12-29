// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Fixed choices that are stored by name. A stored name never changes; the
/// name in the code may.
library;

abstract interface class Stored {
  String get stored;
}

/// The choice stored as [name]. An unknown name means that the data was
/// written by something that is not this app, so it is an error, not a guess.
T choiceStoredAs<T extends Stored>(List<T> values, String name) =>
    values.firstWhere(
      (value) => value.stored == name,
      orElse: () => throw FormatException('"$name" is no $T'),
    );

enum ExerciseKind implements Stored {
  /// Kilos and repetitions.
  weightAndReps('weight_reps'),
  reps('reps'),
  seconds('seconds');

  const ExerciseKind(this.stored);
  @override
  final String stored;
}

/// Whether the muscles of an exercise of the app were compared with studies.
enum CheckState implements Stored {
  checked('checked'),
  guess('guess'),
  notChecked('not_checked');

  const CheckState(this.stored);
  @override
  final String stored;
}

enum MuscleRole implements Stored {
  main('main'),
  helping('helping'),
  light('light');

  const MuscleRole(this.stored);
  @override
  final String stored;
}

/// The 17 areas of the body picture, under the same names as there, and two
/// that the picture does not have.
enum TrainedMuscle implements Stored {
  upperBack('upper_back'),
  frontShoulders('front_shoulders'),
  sideShoulders('side_shoulders'),
  rearShoulders('rear_shoulders'),
  chest('chest'),
  biceps('biceps'),
  triceps('triceps'),
  forearms('forearms'),
  abs('abs'),
  sideAbs('side_abs'),
  lats('lats'),
  lowerBack('lower_back'),
  glutes('glutes'),
  frontThighs('front_thighs'),
  backThighs('back_thighs'),
  innerThighs('inner_thighs'),
  calves('calves'),

  /// Stored, but not on the picture and not counted.
  neck('neck'),
  outerHips('outer_hips');

  const TrainedMuscle(this.stored);
  @override
  final String stored;

  /// Whether sets for it are counted: only for the areas of the body picture.
  bool get isCounted => this != neck && this != outerHips;
}

enum WorkoutState implements Stored {
  running('running'),
  finished('finished');

  const WorkoutState(this.stored);
  @override
  final String stored;
}

/// Where a set was logged.
enum LoggedFrom implements Stored {
  app('app'),
  notification('notification'),
  watch('watch');

  const LoggedFrom(this.stored);
  @override
  final String stored;
}

/// The whole-number unit a body part is measured in.
enum BodyUnit implements Stored {
  grams('g'),
  millimetres('mm'),

  /// Hundredths of a percent: 17.5 % is 1750.
  hundredthPercent('hundredth_percent');

  const BodyUnit(this.stored);
  @override
  final String stored;
}
