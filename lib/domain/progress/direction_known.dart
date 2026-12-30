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

/// Whether more kilos, repetitions or seconds certainly mean stronger.
///
/// With help (a machine that takes weight off, a band under the feet) they can
/// mean the opposite, so such an exercise is not judged at all. The same for
/// the user's own exercises, because the app does not know what their number
/// stands for, and for equipment it does not know.
bool moreMeansStronger(KnownExercise exercise) =>
    !exercise.isOwn &&
    _loggedInFull.contains(exercise.equipment) &&
    !exercise.id.split('_').any(_notLogged.contains);
