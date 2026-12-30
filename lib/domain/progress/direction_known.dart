// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// For which exercises a higher number means a stronger person. In words:
/// `docs/PROGRESS_RULES.md`.
library;

import '../exercises/known_exercise.dart';

/// Equipment of the app's list whose logged number is all there is to lift.
/// Not in it: `bands`, because nobody logs how strong a band is.
const _loggedInFull = {
  'barbell',
  'dumbbell',
  'cable',
  'machine',
  'kettlebell',
  'ez_bar',
  'medicine_ball',
  'exercise_ball',
  'bodyweight',
  'other',
};

/// Parts of a key that say that a band is used or that something helps.
const _notLogged = {'band', 'bands', 'assist', 'assisted', 'assistance'};

/// Exercises that log only seconds although a weight is carried or held.
/// Heavier for a shorter time is progress there, and the app can't see it.
const _loadNotLogged = {
  'farmers_walk',
  'yoke_walk',
  'rickshaw_carry',
  'conans_wheel',
  'plate_pinch',
  'crucifix',
  'standing_olympic_plate_hand_squeeze',
};

/// Why nobody knows whether a higher number means stronger.
enum DirectionUnknown {
  /// One of the user's own: the app does not know what its number stands for.
  ownExercise,

  /// A band, or a machine that takes weight off: more can mean the opposite.
  bandOrHelp,

  /// The weight belongs to the exercise, but only the time is logged.
  loadNotLogged,

  /// Equipment the app does not know.
  equipment,
}

/// Null if more kilos, repetitions or seconds certainly mean stronger.
DirectionUnknown? whyDirectionUnknown(KnownExercise exercise) {
  if (exercise.isOwn) return DirectionUnknown.ownExercise;
  if (exercise.equipment == 'bands' ||
      exercise.id.split('_').any(_notLogged.contains)) {
    return DirectionUnknown.bandOrHelp;
  }
  if (_loadNotLogged.contains(exercise.id)) {
    return DirectionUnknown.loadNotLogged;
  }
  return _loggedInFull.contains(exercise.equipment)
      ? null
      : DirectionUnknown.equipment;
}

/// Whether more kilos, repetitions or seconds certainly mean stronger. An
/// exercise of which that is not known is not judged at all.
bool moreMeansStronger(KnownExercise exercise) =>
    whyDirectionUnknown(exercise) == null;
