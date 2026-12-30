// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// How many sets a week each muscle gets, and from which exercises. Filled by
/// `planned_sets.dart` and `trained_sets.dart`; the rules in words are in
/// `docs/MUSCLE_RULES.md`.
library;

import '../exercises/known_exercise.dart';
import '../model/choices.dart';
import 'set_count.dart';
import 'set_limits.dart';

/// An exercise in a result.
final class CountedExercise {
  const CountedExercise({
    required this.exerciseId,
    required this.known,
    required this.copiedName,
  });

  /// Null if a workout does not lead to its exercise any more.
  final String? exerciseId;

  /// The exercise as it is now; null if it was erased for good.
  final KnownExercise? known;

  /// The name in the newest workout; null for one from a plan, which always
  /// has [known].
  final String? copiedName;

  /// The name in [language], or the copied one if the exercise is gone.
  String nameIn(String language) =>
      known?.nameIn(language) ?? copiedName ?? exerciseId ?? '';
}

/// What one exercise gave one muscle.
final class ExerciseShare {
  const ExerciseShare({
    required this.exercise,
    required this.perWeek,
    required this.sets,
    required this.workouts,
    required this.isNotChecked,
  });

  final CountedExercise exercise;

  /// Its part of the number of the muscle; all parts together are that number.
  final SetCount perWeek;

  /// Sets as the user counts them, each as one, also for a helping muscle. In
  /// the whole time looked at: for 14 days this is no average.
  final int sets;

  /// In how many workouts, also in the whole time.
  final int workouts;

  /// Whether nobody has compared these muscles with studies yet.
  final bool isNotChecked;
}

final class MuscleSets {
  const MuscleSets(this.muscle, this.perWeek, this.from);

  final TrainedMuscle muscle;
  final SetCount perWeek;

  /// Where it comes from, the most first. Without exercises that use the
  /// muscle only lightly, because they give nothing.
  final List<ExerciseShare> from;

  MuscleLevel level(MuscleLimits limits) => limits.of(muscle).levelOf(perWeek);
}

final class MuscleBalance {
  const MuscleBalance._(this.muscles, this.notChecked, {required this.hasSets});

  /// Every muscle of the body picture, also those without a set, in the order
  /// of [TrainedMuscle].
  final Map<TrainedMuscle, MuscleSets> muscles;

  /// The different exercises with sets whose muscles nobody has compared with
  /// studies yet, in the order in which they were counted. They are counted
  /// all the same.
  final List<CountedExercise> notChecked;

  /// Whether there was any set that counts. The balance can be empty all the
  /// same: after sets for the neck, the outer hips or lightly used muscles.
  final bool hasSets;

  /// Whether no muscle got anything.
  bool get isEmpty => muscles.values.every((it) => it.perWeek.isNone);

  /// For example all that are "not trained".
  List<TrainedMuscle> withLevel(MuscleLevel level, MuscleLimits limits) => [
    for (final it in muscles.values)
      if (it.level(limits) == level) it.muscle,
  ];
}

/// Adds up sets, for both kinds of balance in the same way.
final class BalanceCounter {
  BalanceCounter(this._perWeek);

  /// Makes the count per week out of the halves of the whole time.
  final SetCount Function(int halves) _perWeek;
  final _exercises = <Object, _Exercise>{};

  /// [sets] sets of [exercise] in [workouts] workouts that are named by
  /// [occasion]. If the exercise comes twice on the same occasion, its
  /// workouts are counted once.
  void add(
    CountedExercise exercise, {
    required Map<TrainedMuscle, MuscleRole> muscles,
    required int sets,
    required String occasion,
    int workouts = 1,
    required bool isNotChecked,
  }) {
    if (sets == 0) return;
    // An exercise without a link is known by its name; a record can never be
    // equal to an id.
    final key = exercise.exerciseId ?? (name: exercise.copiedName);
    final counted = _exercises.putIfAbsent(key, () => _Exercise(exercise));
    if (isNotChecked) counted.isNotChecked = true;
    for (final MapEntry(key: muscle, value: role) in muscles.entries) {
      final halves = halfSetsFor(role);
      if (halves == 0) continue;
      final part = counted.parts.putIfAbsent(muscle, _Part.new)
        ..halves += halves * sets
        ..sets += sets
        ..occasions[occasion] = workouts;
      if (isNotChecked) part.isNotChecked = true;
    }
  }

  MuscleBalance get result => MuscleBalance._(
    {
      for (final muscle in TrainedMuscle.values)
        if (muscle.isCounted) muscle: _of(muscle),
    },
    [
      for (final it in _exercises.values)
        if (it.isNotChecked) it.exercise,
    ],
    hasSets: _exercises.isNotEmpty,
  );

  MuscleSets _of(TrainedMuscle muscle) {
    final parts = [
      for (final it in _exercises.values)
        if (it.parts[muscle] case final part?) (it.exercise, part),
    ];
    // Equal ones stay in the order in which they were counted.
    final inOrder = parts.indexed.toList()
      ..sort((a, b) {
        final byHalves = b.$2.$2.halves.compareTo(a.$2.$2.halves);
        return byHalves != 0 ? byHalves : a.$1.compareTo(b.$1);
      });
    return MuscleSets(
      muscle,
      _perWeek(parts.fold(0, (sum, it) => sum + it.$2.halves)),
      [
        for (final (_, (exercise, part)) in inOrder)
          ExerciseShare(
            exercise: exercise,
            perWeek: _perWeek(part.halves),
            sets: part.sets,
            workouts: part.occasions.values.fold(0, (sum, it) => sum + it),
            isNotChecked: part.isNotChecked,
          ),
      ],
    );
  }
}

final class _Exercise {
  _Exercise(this.exercise);
  final CountedExercise exercise;
  final parts = <TrainedMuscle, _Part>{};
  bool isNotChecked = false;
}

final class _Part {
  int halves = 0;
  int sets = 0;
  final occasions = <String, int>{};
  bool isNotChecked = false;
}
