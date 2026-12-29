// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What the numbers of one set mean. In words: `docs/WORKOUT_RULES.md`.
library;

import '../model/choices.dart';
import '../model/records.dart';

/// The word for a set, by its repetitions alone (D-010).
enum SetWord {
  maxStrength(1),
  muscleBuilding(7),
  endurance(21);

  const SetWord(this.fromReps);

  /// The smallest number of repetitions with this word.
  final int fromReps;

  /// Null for a set that is measured in seconds, and for no repetitions.
  static SetWord? of(int? reps) =>
      values.reversed.where((it) => (reps ?? 0) >= it.fromReps).firstOrNull;
}

extension EffortRules on Effort {
  /// Whether this can be stored as a set of an exercise of this [kind]. Kilos
  /// may be zero, repetitions and seconds not.
  bool isWholeSetOf(ExerciseKind kind) {
    bool some(int? number) => number != null && number > 0;
    return switch (kind) {
      ExerciseKind.weightAndReps =>
        weightGrams != null &&
            weightGrams! >= 0 &&
            some(reps) &&
            seconds == null,
      ExerciseKind.reps => some(reps) && weightGrams == null && seconds == null,
      ExerciseKind.seconds =>
        some(seconds) && weightGrams == null && reps == null,
    };
  }

  /// Only the numbers that an exercise of this [kind] has.
  Effort onlyFor(ExerciseKind kind) => switch (kind) {
    ExerciseKind.weightAndReps => Effort(weightGrams: weightGrams, reps: reps),
    ExerciseKind.reps => Effort(reps: reps),
    ExerciseKind.seconds => Effort(seconds: seconds),
  };

  bool isSameAs(Effort other) =>
      weightGrams == other.weightGrams &&
      reps == other.reps &&
      seconds == other.seconds;

  /// The one definition of "better than last time": more weight with at least
  /// as many repetitions, or more repetitions with at least the same weight.
  /// Seconds count like repetitions. More weight with fewer repetitions is
  /// neither better nor worse.
  bool isBetterThan(Effort before) {
    if ((weightGrams == null) != (before.weightGrams == null)) return false;
    final amount = reps ?? seconds;
    final amountBefore = (reps != null) ? before.reps : before.seconds;
    if (amount == null || amountBefore == null) return false;
    final weight = weightGrams ?? 0;
    final weightBefore = before.weightGrams ?? 0;
    return weight >= weightBefore &&
        amount >= amountBefore &&
        (weight > weightBefore || amount > amountBefore);
  }
}
