// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import '../model/records.dart';
import '../workout/effort_rules.dart';

/// What an exercise asks for in each of its sets, in a plan or in the copy a
/// workout has of it (D-059).
///
/// Most people do the same in every set. Then [target] says it all and there
/// is nothing in [own]. If the sets differ, [target] is the heaviest of them,
/// for everything that asks for a single number.
final class SetGoals {
  const SetGoals.same(this.sets, this.target) : own = const {};

  const SetGoals._(this.sets, this.target, this.own);

  /// The goals of the sets in their order, at least one.
  factory SetGoals.each(List<Effort> goals) {
    if (goals.every((it) => it.isSameAs(goals.first))) {
      return SetGoals.same(goals.length, goals.first);
    }
    return SetGoals._(goals.length, goals.reduce(_heavier), {
      for (final (index, goal) in goals.indexed) index + 1: goal,
    });
  }

  /// From an exercise and its rows. Whatever the rows say, every set has a
  /// goal: one without a row has the numbers of the exercise, and a row for a
  /// set the exercise doesn't have counts for nothing.
  factory SetGoals.stored(int sets, Effort target, Iterable<SetGoal> rows) {
    final own = {
      for (final it in rows)
        if (it.position <= sets) it.position: it.goal,
    };
    return own.values.every((it) => it.isSameAs(target))
        ? SetGoals.same(sets, target)
        : SetGoals._(sets, target, own);
  }

  final int sets;

  /// The goal of every set, or if they [differ] that of the heaviest one.
  final Effort target;

  /// By the place of the set, from 1. Empty unless they [differ].
  final Map<int, Effort> own;

  bool get differ => own.isNotEmpty;

  /// The goals of all sets in their order.
  List<Effort> get each => [
    for (var place = 1; place <= sets; place++) of(place),
  ];

  /// The goal of the set with this place, from 1. A set beyond the last one
  /// goes on like it.
  Effort of(int place) => own[min(place, sets)] ?? target;

  /// The same with another number of sets. The last ones go; new ones are like
  /// the last one.
  SetGoals withSets(int count) => changedTo(sets: count, target: target);

  /// For whoever knows only a single number: the new [target] is for the sets
  /// that had the old one. The goals of the others stay.
  SetGoals changedTo({required int sets, required Effort target}) => differ
      ? SetGoals.each([
          for (var place = 1; place <= sets; place++)
            of(place).isSameAs(this.target) ? target : of(place),
        ])
      : SetGoals.same(sets, target);

  bool isSameAs(SetGoals other) {
    if (sets != other.sets) return false;
    if (!differ && !other.differ) return target.isSameAs(other.target);
    for (var place = 1; place <= sets; place++) {
      if (!of(place).isSameAs(other.of(place))) return false;
    }
    return true;
  }

  /// The one with more weight; with the same weight the one with more
  /// repetitions or seconds; then the earlier one.
  static Effort _heavier(Effort one, Effort other) {
    final weight = (other.weightGrams ?? -1).compareTo(one.weightGrams ?? -1);
    final amount = (other.reps ?? other.seconds ?? -1).compareTo(
      one.reps ?? one.seconds ?? -1,
    );
    return weight > 0 || weight == 0 && amount > 0 ? other : one;
  }
}
