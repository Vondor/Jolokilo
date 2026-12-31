// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What trying a change means in numbers, for each plan that has the exercise.
/// In words: `docs/PROGRESS_RULES.md`.
library;

import 'dart:math';

import '../model/records.dart';
import '../plans/set_goals.dart';
import '../workout/effort_rules.dart';
import 'comparable.dart';
import 'questions.dart';

/// How many sets, and the weight, repetitions or seconds of each.
typedef Numbers = ({int sets, Effort effort});

/// The exercise at one place in a plan, and what was last done with that plan.
final class PlaceInPlan {
  const PlaceInPlan(
    this.row, {
    required this.goals,
    required this.planName,
    this.done = const [],
  });

  final PlanExercise row;
  final SetGoals goals;
  final String planName;

  /// The workouts with this plan, the newest first.
  final List<WorkoutValue> done;
}

/// What changes at one place: exactly what is different in [before] and [after].
final class PlaceChange {
  const PlaceChange(
    this.place, {
    required this.base,
    required this.before,
    required this.after,
  });

  /// Null if no plan has the exercise: then the user has to think of it.
  final PlaceInPlan? place;

  /// What the user really does, where the change is counted from. A plan can
  /// say something else.
  final Numbers base;

  /// The plan's own numbers, to go back to. Without a plan those of [base].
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
///
/// None at all if [haveDifferentSets]: every plan would change, and that one
/// could not.
List<SuggestedChange> suggestedChanges(
  List<ProgressChange> changes, {
  required List<PlaceInPlan> places,
  required List<WorkoutValue> values,
}) {
  if (haveDifferentSets(places)) return const [];
  final now = <PlaceChange>[
    for (final (place, isOnly) in _onePerPlan(places))
      if ((sets: place.row.sets, effort: place.row.target) case final plan)
        PlaceChange(
          place,
          base: _inUse(place, isOnly: isOnly),
          before: plan,
          after: plan,
        ),
    if (places.isEmpty && values.isNotEmpty)
      if ((
            sets: values.last.done.length,
            effort: _usual(values.last, const Effort(), isOnly: true),
          )
          case final done)
        PlaceChange(null, base: done, before: done, after: done),
  ];
  return [
    for (final change in changes)
      if ([
            for (final PlaceChange(:place, :base, :before) in now)
              if (_changed(change, base, before) case final after?)
                PlaceChange(place, base: base, before: before, after: after),
          ]
          case final its when its.isNotEmpty)
        SuggestedChange(change, its),
  ];
}

/// Whether the sets differ at a place that a test would change. A test keeps
/// one number for all sets, so it could not put such a place back exactly as it
/// was.
bool haveDifferentSets(List<PlaceInPlan> places) =>
    _onePerPlan(places).any((it) => it.$1.goals.differ);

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

/// The numbers of the [plan] after [change], counted from what is really done,
/// the [base]. Only what the change is about becomes different, unless the user
/// does another weight than the plan says: then both numbers come from there.
///
/// Null if it is not possible, or if the plan already asks for as much: then
/// there would be nothing to change in it.
Numbers? _changed(ProgressChange change, Numbers base, Numbers plan) {
  final Effort(weightGrams: weight, :reps, :seconds) = base.effort;
  final planned = plan.effort;
  final isSameWeight = weight == planned.weightGrams;
  final isHeavier = (weight ?? -1) > (planned.weightGrams ?? -1);
  Numbers sets(int count) => (sets: count, effort: plan.effort);
  Numbers effort(Effort effort) => (sets: plan.sets, effort: effort);
  switch (change) {
    case ProgressChange.moreSets:
      return base.sets < _mostSets ? sets(base.sets + 1) : null;
    case ProgressChange.fewerSets:
      return base.sets == plan.sets && plan.sets > 1
          ? sets(plan.sets - 1)
          : null;
    case ProgressChange.moreWeight:
      if (weight == null || weight == 0) return null;
      final more = weight + (weight >= _heavyGrams ? _step : _smallStep);
      return more > (planned.weightGrams ?? -1)
          ? effort(
              Effort(
                weightGrams: more,
                reps: isSameWeight ? planned.reps : reps,
              ),
            )
          : null;
    case ProgressChange.longerSets when seconds != null:
      // A tenth, in steps of 5.
      final more = seconds + max(1, (seconds / 50).round()) * 5;
      return more > (planned.seconds ?? -1)
          ? effort(Effort(seconds: more))
          : null;
    case ProgressChange.longerSets:
      final more = _moreReps(reps);
      return more != null && (isHeavier || more > (planned.reps ?? -1))
          ? effort(Effort(weightGrams: weight, reps: more))
          : null;
  }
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
