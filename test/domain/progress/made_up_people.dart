// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// People who do not exist: their true strength is known, so the rules can be
/// wrong about them and be caught.
library;

import 'dart:math';

import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/comparable.dart';

Moment onDay(int day, {int hour = 18}) => Moment(
  DateTime.utc(2025).add(Duration(days: day, hours: hour)),
  offsetMinutes: 0,
);

/// A finished workout with one exercise.
ExerciseWorkout workoutOn(
  int day,
  List<Effort> sets, {
  ExerciseKind kind = ExerciseKind.weightAndReps,
  int hour = 18,
  String? plan,
}) => ExerciseWorkout(
  Workout(
    id: 'w$day.$hour',
    planId: plan,
    folderId: null,
    planName: null,
    folderName: null,
    started: onDay(day, hour: hour),
    ended: onDay(day, hour: hour + 1),
  ),
  kind: kind,
  sets: [
    for (final (index, it) in sets.indexed)
      LoggedSet(
        id: '$day.$hour.$index',
        workoutExerciseId: '$day.$hour',
        position: index + 1,
        done: it,
        logged: onDay(day, hour: hour),
      ),
  ],
);

Effort kilos(double weight, int reps) =>
    Effort(weightGrams: (weight * 1000).round(), reps: reps);

/// How somebody trains.
enum Style {
  /// Does as many repetitions as possible with a weight for 6 to 10.
  toTheLimit(6, 10),

  /// The same with 10 to 15, so that a maximum can't be estimated.
  longSets(10, 15),

  /// Stops at 8 repetitions, and takes more weight once there are clearly
  /// more left, less once 8 are not reached twice in a row.
  asPlanned(8, 8);

  const Style(this.from, this.to);
  final int from, to;
}

final class Person {
  Person(
    int seed, {
    required this.strength,
    this.scatter = 3,
    this.style = Style.toTheLimit,
    this.daysBetween = const [3, 4],
    this.badSpells = 0,
    this.isAway = _never,
    this.setsOn = _threeSets,
  }) : _random = Random(seed);

  static bool _never(int day) => false;
  static int _threeSets(int day) => 3;

  final Random _random;

  /// The true maximum on a day, in percent of that on day 0.
  final double Function(int day) strength;

  /// How much the days differ, in percent (one standard deviation).
  final double scatter;
  final Style style;
  final List<int> daysBetween;

  /// How much a good or bad day carries over to the next workout, 0 to 1.
  final double badSpells;
  final bool Function(int day) isAway;
  final int Function(int day) setsOn;

  double _normal() =>
      sqrt(-2 * log(1 - _random.nextDouble())) *
      cos(2 * pi * _random.nextDouble());

  List<ExerciseWorkout> train(int days) {
    final result = <ExerciseWorkout>[];
    var weight = _step(100 / (1 + (style.from + 2) / 30));
    var form = _normal(), missed = 0;
    for (
      var (day, i) = (0, 0);
      day < days;
      day += daysBetween[i++ % daysBetween.length]
    ) {
      form = badSpells * form + sqrt(1 - badSpells * badSpells) * _normal();
      if (isAway(day)) continue;
      final today = strength(day) * (1 + scatter / 100 * form);
      final sets = <Effort>[];
      for (var set = 0; set < setsOn(day); set++) {
        // Each set takes 2 % and has a small scatter of its own.
        final max = today * (1 - 0.02 * set) * (1 + 0.01 * _normal());
        final possible = (30 * (max / weight - 1)).floor();
        final reps = style == Style.asPlanned
            ? min(possible, style.to)
            : possible;
        if (reps > 0) sets.add(kilos(weight, reps));
      }
      if (sets.isNotEmpty) result.add(workoutOn(day, sets));
      final first = (30 * (today / weight - 1)).floor();
      final enough = style == Style.asPlanned ? style.to + 2 : style.to;
      missed = first < style.from ? missed + 1 : 0;
      if (first > enough) {
        weight = _step(weight + 2.5);
      } else if (missed >= 2 && weight > 2.5) {
        weight = _step(weight - 2.5);
        missed = 0;
      }
    }
    return result;
  }

  double _step(double weight) => max(2.5, (weight / 2.5).round() * 2.5);
}
