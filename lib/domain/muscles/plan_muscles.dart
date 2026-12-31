// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What the workouts with one plan gave each muscle, over all the years. In
/// words: `docs/MUSCLE_RULES.md`.
library;

import '../model/choices.dart';
import '../model/moment.dart';
import '../model/records.dart';
import 'set_count.dart';

/// One finished workout with the plan.
final class PlanWorkout {
  const PlanWorkout(this.started, this._halves);

  final Moment started;
  final Map<TrainedMuscle, int> _halves;

  /// What it gave [muscle], counted as everywhere. None is a number, too.
  SetCount setsOf(TrainedMuscle muscle) =>
      SetCount.halves(_halves[muscle] ?? 0);
}

/// Sets that count, of one muscle in one role in one workout; without a muscle
/// for an exercise that has none.
typedef RoleSets = ({
  String workoutId,
  Moment started,
  TrainedMuscle? muscle,
  MuscleRole? role,
  int sets,
});

final class PlanMuscles {
  factory PlanMuscles(Plan plan, Iterable<RoleSets> rows) {
    final started = <String, Moment>{};
    final halves = <String, Map<TrainedMuscle, int>>{};
    for (final it in rows) {
      started[it.workoutId] = it.started;
      final its = halves[it.workoutId] ??= {};
      final muscle = it.muscle, role = it.role;
      if (muscle != null && role != null && muscle.isCounted) {
        its[muscle] = (its[muscle] ?? 0) + it.sets * halfSetsFor(role);
      }
    }
    final ids = [...started.keys]
      ..sort((a, b) {
        final byTime = started[a]!.utc.compareTo(started[b]!.utc);
        return byTime != 0 ? byTime : a.compareTo(b);
      });
    return PlanMuscles._(plan, [
      for (final id in ids) PlanWorkout(started[id]!, halves[id]!),
    ]);
  }

  const PlanMuscles._(this.plan, this.workouts);

  final Plan plan;

  /// The oldest first, whatever the plan asked for at that time.
  final List<PlanWorkout> workouts;

  /// Those that got anything in [some] workouts, the most first.
  static List<TrainedMuscle> musclesOf(List<PlanWorkout> some) {
    int sum(TrainedMuscle muscle) =>
        some.fold(0, (sum, it) => sum + (it._halves[muscle] ?? 0));
    final muscles = [
      for (final it in TrainedMuscle.values)
        if (sum(it) > 0) it,
    ];
    return muscles..sort((a, b) {
      final bySets = sum(b).compareTo(sum(a));
      return bySets != 0 ? bySets : a.index.compareTo(b.index);
    });
  }
}
