// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What trying a change means in numbers, for each plan that has the exercise.
/// In words: `docs/PROGRESS_RULES.md`.
library;

import 'dart:math';

import '../model/records.dart';
import '../workout/effort_rules.dart';
import 'comparable.dart';
import 'questions.dart';

/// How many sets, and the weight, repetitions or seconds of each.
typedef Numbers = ({int sets, Effort effort});

/// The exercise at one place in a plan, and what was last done with that plan.
final class PlaceInPlan {
  const PlaceInPlan(this.row, {required this.planName, this.done = const []});

  final PlanExercise row;
  final String planName;

  /// The workouts with this plan, the newest first.
  final List<WorkoutValue> done;
}

/// What changes at one place.
final class PlaceChange {
  const PlaceChange(this.place, {required this.before, required this.after});

  /// Null if no plan has the exercise: then the user has to think of it.
  final PlaceInPlan? place;
  final Numbers before;
  final Numbers after;
}

final class SuggestedChange {
  const SuggestedChange(this.change, this.places);

  final ProgressChange change;

  /// Never empty. At most one for each plan.
  final List<PlaceChange> places;
}

/// So many sets can stand in a plan.
const _mostSets = 99;

/// From this weight on "a little more" is [_step], below it [_smallStep].
const _heavyGrams = 25000;
const _step = 2500;
const _smallStep = 1000;

/// So many workouts in a row with more sets than planned are a habit.
const _habit = 3;

/// [changes] with their numbers, without those that are not possible, such as
/// one set less than one. [places] are those in the plans that are in use.
/// If there are none, the numbers come from the last of [values].
List<SuggestedChange> suggestedChanges(
  List<ProgressChange> changes, {
  required List<PlaceInPlan> places,
  required List<WorkoutValue> values,
}) {
  final now = <(PlaceInPlan?, Numbers)>[
    for (final (place, isOnly) in _onePerPlan(places))
      (place, _inUse(place, isOnly: isOnly)),
    if (places.isEmpty && values.isNotEmpty)
      (
        null,
        (
          sets: values.last.done.length,
          effort: _usual(values.last, const Effort(), isOnly: true),
        ),
      ),
  ];
  return [
    for (final change in changes)
      if ([
            for (final (place, before) in now)
              if (_changed(change, before) case final after?)
                PlaceChange(place, before: before, after: after),
          ]
          case final its when its.isNotEmpty)
        SuggestedChange(change, its),
  ];
}

/// If a plan has the exercise twice, only the heavier place changes: the
/// lighter one is meant to be light. Also says whether it is the only one.
Iterable<(PlaceInPlan, bool)> _onePerPlan(List<PlaceInPlan> places) {
  final byPlan = <String, List<PlaceInPlan>>{};
  for (final it in places) {
    (byPlan[it.row.planId] ??= []).add(it);
  }
  int weight(PlaceInPlan it) => it.row.target.weightGrams ?? -1;
  return byPlan.values.map(
    (its) =>
        (its.reduce((a, b) => weight(b) > weight(a) ? b : a), its.length == 1),
  );
}

/// What the user really does with this plan. A plan often says less than that,
/// because the app goes on from the last workout.
Numbers _inUse(PlaceInPlan place, {required bool isOnly}) {
  final PlaceInPlan(:row, :done) = place;
  final last = done.firstOrNull;
  if (last == null) return (sets: row.sets, effort: row.target);
  final counts = [for (final it in done.take(_habit)) it.done.length];
  final fewest = counts.reduce(min);
  final isNewer = row.numbersChanged?.isAfter(last.started.utc) ?? false;
  final isWhole =
      row.target.weightGrams != null || last.best.weightGrams == null;
  return (
    sets: isOnly && counts.length == _habit ? max(row.sets, fewest) : row.sets,
    effort: isNewer && isWhole
        ? row.target
        : _usual(last, row.target, isOnly: isOnly),
  );
}

/// The weight of [planned] if [last] had it, otherwise the one of most sets,
/// or the heaviest if the exercise stands in the plan twice; and what was
/// usually done with it.
Effort _usual(WorkoutValue last, Effort planned, {required bool isOnly}) {
  int? middle(Iterable<int?> numbers) {
    final some = [...numbers.nonNulls]..sort();
    return some.isEmpty ? null : some[(some.length - 1) ~/ 2];
  }

  final weights = [for (final it in last.done) ?it.weightGrams];
  int? weight;
  if (weights.isNotEmpty) {
    int count(int weight) => weights.where((it) => it == weight).length;
    weight = weights.contains(planned.weightGrams)
        ? planned.weightGrams
        : !isOnly
        ? weights.reduce(max)
        : weights.reduce((a, b) {
            final more = count(b).compareTo(count(a));
            return more > 0 || more == 0 && b > a ? b : a;
          });
  }
  final its = last.done.where((it) => it.weightGrams == weight);
  return Effort(
    weightGrams: weight,
    reps: middle(its.map((it) => it.reps)),
    seconds: middle(its.map((it) => it.seconds)),
  );
}

Numbers? _changed(ProgressChange change, Numbers now) {
  final (:sets, :effort) = now;
  final Effort(weightGrams: weight, :reps, :seconds) = effort;
  return switch (change) {
    ProgressChange.moreSets =>
      sets < _mostSets ? (sets: sets + 1, effort: effort) : null,
    ProgressChange.fewerSets =>
      sets > 1 ? (sets: sets - 1, effort: effort) : null,
    ProgressChange.moreWeight =>
      weight == null || weight == 0
          ? null
          : (
              sets: sets,
              effort: Effort(
                weightGrams:
                    weight + (weight >= _heavyGrams ? _step : _smallStep),
                reps: reps,
              ),
            ),
    ProgressChange.longerSets when seconds != null => (
      sets: sets,
      // A tenth, in steps of 5.
      effort: Effort(seconds: seconds + max(1, (seconds / 50).round()) * 5),
    ),
    ProgressChange.longerSets => switch (_moreReps(reps)) {
      null => null,
      final more => (
        sets: sets,
        effort: Effort(weightGrams: weight, reps: more),
      ),
    },
  };
}

/// One or two more, but only within what the sets are now (D-010): from 7 or
/// 21 repetitions on they would become another kind of training.
int? _moreReps(int? reps) {
  if (reps == null || reps < 1) return null;
  for (final more in [if (reps >= 10) 2, 1]) {
    if (SetWord.of(reps + more) == SetWord.of(reps)) return reps + more;
  }
  return null;
}
