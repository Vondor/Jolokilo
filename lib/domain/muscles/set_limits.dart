// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';
import 'set_count.dart';

/// How much a muscle is trained. "Maybe too much" is not one of them: it needs
/// falling performance, too, and is decided in `too_much.dart`.
enum MuscleLevel { nothing, little, enough, lot }

/// From how many sets a week it is "enough", and up to how many. Both numbers
/// themselves are still "enough".
final class SetLimits {
  const SetLimits._(this.enoughFrom, this.enoughUpTo);

  /// Null if these are no limits: "enough" has to start at 1 or more, and must
  /// not end before it starts.
  static SetLimits? of({required int enoughFrom, required int enoughUpTo}) =>
      enoughFrom < 1 || enoughUpTo < enoughFrom
      ? null
      : SetLimits._(enoughFrom, enoughUpTo);

  /// Starting values from studies (`docs/RESEARCH.md`, "How much is too little
  /// or too much").
  static const standard = SetLimits._(10, 20);

  final int enoughFrom;
  final int enoughUpTo;

  MuscleLevel levelOf(SetCount count) => count.isNone
      ? MuscleLevel.nothing
      : count.compareToSets(enoughFrom) < 0
      ? MuscleLevel.little
      : count.compareToSets(enoughUpTo) <= 0
      ? MuscleLevel.enough
      : MuscleLevel.lot;

  @override
  bool operator ==(Object other) =>
      other is SetLimits &&
      other.enoughFrom == enoughFrom &&
      other.enoughUpTo == enoughUpTo;

  @override
  int get hashCode => Object.hash(enoughFrom, enoughUpTo);

  @override
  String toString() => 'enough from $enoughFrom to $enoughUpTo';
}

/// The limits of the user: one pair for all muscles, and others for single
/// muscles, which win.
final class MuscleLimits {
  const MuscleLimits({
    this.forAll = SetLimits.standard,
    this.forOne = const {},
  });

  final SetLimits forAll;
  final Map<TrainedMuscle, SetLimits> forOne;

  SetLimits of(TrainedMuscle muscle) => forOne[muscle] ?? forAll;
}
