// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/plan_change.dart';
import 'package:jolokilo/domain/progress/questions.dart';

import 'made_up_people.dart';

WorkoutValue _done(int day, List<Effort> sets) =>
    valuesOf([workoutOn(day, sets)], now: onDay(900)).single;

PlaceInPlan _place(
  Effort target, {
  String plan = 'Push',
  String id = 'a',
  int sets = 3,
  int? changedOn,
  SetGoals? goals,
  List<WorkoutValue> done = const [],
}) => PlaceInPlan(
  PlanExercise(
    id: id,
    planId: plan,
    exerciseId: 'x',
    position: 0,
    sets: sets,
    target: target,
    restSeconds: 60,
    numbersChanged: changedOn == null ? null : onDay(changedOn).utc,
  ),
  goals: goals ?? SetGoals.same(sets, target),
  planName: plan,
  done: done,
);

/// What a change makes of the places: sets, kilos, repetitions, seconds.
List<(int, double?, int?, int?)> _after(
  ProgressChange change,
  List<PlaceInPlan> places, {
  List<WorkoutValue> values = const [],
}) => [
  for (final it in suggestedChanges([change], places: places, values: values))
    for (final PlaceChange(:after) in it.places)
      (
        after.sets,
        after.effort.weightGrams == null
            ? null
            : after.effort.weightGrams! / 1000,
        after.effort.reps,
        after.effort.seconds,
      ),
];

void main() {
  test('nothing if the sets differ at a place that would change', () {
    final own = SetGoals.each([kilos(60, 12), kilos(80, 8), kilos(80, 8)]);
    final light = SetGoals.each([kilos(40, 15), kilos(30, 15)]);
    final flat = _place(kilos(80, 8));
    for (final change in ProgressChange.values) {
      final values = [
        _done(1, [kilos(80, 8)]),
      ];
      final pyramid = _place(kilos(80, 8), goals: own);
      expect(_after(change, [pyramid], values: values), isEmpty);
      // Every plan would change, so not in the others alone either.
      expect(
        _after(change, [flat, _place(kilos(80, 8), plan: 'Pull', goals: own)]),
        isEmpty,
      );
      // A lighter one beside it would stay as it is.
      expect(
        _after(change, [
          flat,
          _place(light.target, id: 'b', sets: 2, goals: light),
        ]),
        hasLength(1),
      );
    }
  });

  test('sets change by one, and never below one', () {
    expect(_after(.moreSets, [_place(kilos(80, 8))]), [(4, 80, 8, null)]);
    expect(_after(.fewerSets, [_place(kilos(80, 8))]), [(2, 80, 8, null)]);
    expect(_after(.fewerSets, [_place(kilos(80, 8), sets: 1)]), isEmpty);
    expect(_after(.moreSets, [_place(kilos(80, 8), sets: 99)]), isEmpty);
  });

  test('a little more weight is less for light weights', () {
    expect(_after(.moreWeight, [_place(kilos(80, 8))]), [(3, 82.5, 8, null)]);
    expect(_after(.moreWeight, [_place(kilos(12, 8))]), [(3, 13, 8, null)]);
    expect(_after(.moreWeight, [_place(kilos(0, 8))]), isEmpty);
    expect(_after(.moreWeight, [_place(const Effort(reps: 8))]), isEmpty);
  });

  test('longer sets stay the same kind of training', () {
    int? reps(int now) =>
        _after(.longerSets, [_place(Effort(reps: now))]).firstOrNull?.$3;
    expect(
      [5, 6, 8, 12, 18, 19, 20, 25].map(reps),
      [6, null, 9, 14, 20, 20, null, 27], //
    );
    int? seconds(int now) =>
        _after(.longerSets, [_place(Effort(seconds: now))]).first.$4;
    expect([20, 60, 120].map(seconds), [25, 65, 130]);
  });

  test('starts from what was really done, not from an old plan', () {
    final done = [
      _done(20, [kilos(80, 8), kilos(80, 8), kilos(80, 7)]),
    ];
    expect(_after(.moreWeight, [_place(kilos(60, 10), done: done)]), [
      (3, 82.5, 8, null),
    ]);
    // A plan changed after that counts, unless it says no weight.
    expect(
      _after(.moreWeight, [_place(kilos(85, 5), done: done, changedOn: 30)]),
      [(3, 87.5, 5, null)],
    );
    expect(
      _after(.moreWeight, [
        _place(const Effort(reps: 5), done: done, changedOn: 30),
      ]),
      [(3, 82.5, 8, null)],
    );
  });

  test('only what the change is about becomes different', () {
    // The plan asks for 8 repetitions, last time there were 7.
    final done = [
      _done(20, [kilos(80, 7), kilos(80, 7)]),
    ];
    final place = _place(kilos(80, 8), done: done);
    expect(_after(.moreWeight, [place]), [(3, 82.5, 8, null)]);
    expect(_after(.moreSets, [place]), [(4, 80, 8, null)]);
    final change = suggestedChanges(
      [.moreWeight],
      places: [place],
      values: [],
    ).single.places.single;
    expect((change.before.sets, change.before.effort.reps), (3, 8));
    expect(change.base.effort.reps, 7);
  });

  test('nothing is suggested that the plan already asks for', () {
    PlaceInPlan place(Effort plan, Effort done, {int sets = 3}) => _place(
      plan,
      sets: sets,
      done: [
        for (final day in [20, 18, 16]) _done(day, List.filled(4, done)),
      ],
    );
    expect(_after(.longerSets, [place(kilos(80, 8), kilos(80, 7))]), isEmpty);
    expect(_after(.moreWeight, [place(kilos(77.5, 8), kilos(75, 8))]), isEmpty);
    // Four sets are done, so one less is what the plan says.
    expect(_after(.fewerSets, [place(kilos(80, 8), kilos(80, 8))]), isEmpty);
    expect(
      _after(.longerSets, [
        place(const Effort(seconds: 65), const Effort(seconds: 60)),
      ]),
      isEmpty,
    );
  });

  test('one heavy day does not decide, the usual weight does', () {
    final done = [
      _done(20, [kilos(100, 3), kilos(80, 8), kilos(80, 8)]),
    ];
    expect(_after(.moreWeight, [_place(kilos(70, 8), done: done)]), [
      (3, 82.5, 8, null),
    ]);
    expect(_after(.moreWeight, [_place(kilos(100, 3), done: done)]), [
      (3, 102.5, 3, null),
    ]);
  });

  test('more sets than planned count once they are a habit', () {
    List<WorkoutValue> days(List<int> counts) => [
      for (final (i, count) in counts.indexed)
        _done(90 - i, List.filled(count, kilos(80, 8))),
    ];
    int after(List<int> counts) =>
        _after(.moreSets, [_place(kilos(80, 8), done: days(counts))]).single.$1;
    expect(after([5, 5, 4, 3]), 5);
    expect(after([5, 5]), 4);
    expect(after([2, 2, 2]), 4);
  });

  test('every plan changes once, at its heavier place', () {
    final places = [
      _place(kilos(60, 12)),
      _place(kilos(80, 5), id: 'b'),
      _place(kilos(70, 8), plan: 'Chest', id: 'c', sets: 1),
    ];
    final more = suggestedChanges([.moreSets], places: places, values: []);
    expect(more.single.places.map((it) => it.place!.row.id), ['b', 'c']);
    // A plan where it is not possible is left alone.
    final fewer = suggestedChanges([.fewerSets], places: places, values: []);
    expect(fewer.single.places.map((it) => it.place!.row.id), ['b']);
  });

  test('without a plan the last workout counts', () {
    final values = [_done(20, List.filled(4, kilos(80, 8)))];
    final all = suggestedChanges(
      [.moreSets, .moreWeight],
      places: [],
      values: values,
    );
    expect(all.first.places.single.place, isNull);
    expect(all.first.places.single.before.sets, 4);
    expect(_after(.moreWeight, [], values: values), [(4, 82.5, 8, null)]);
  });
}
