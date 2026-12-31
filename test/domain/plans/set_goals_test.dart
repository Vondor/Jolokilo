// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';

Effort _kilos(int kilos, int reps) =>
    Effort(weightGrams: kilos * 1000, reps: reps);

String _show(Effort it) => '${it.weightGrams} ${it.reps} ${it.seconds}';

/// Each set, and the one number for all.
List<String> _all(SetGoals it) => [
  for (var place = 1; place <= it.sets; place++) _show(it.of(place)),
  '= ${_show(it.target)}',
];

void main() {
  final pyramid = SetGoals.each([
    _kilos(60, 12),
    _kilos(80, 8),
    _kilos(70, 10),
  ]);

  test('the same in every set is one entry', () {
    final goals = SetGoals.each([_kilos(80, 8), _kilos(80, 8)]);
    expect((goals.differ, goals.sets, goals.own.length), (false, 2, 0));
    expect(_show(goals.target), '80000 8 null');
  });

  test('the one number is that of the heaviest set', () {
    expect(pyramid.differ, isTrue);
    expect(_all(pyramid).last, '= 80000 8 null');
    void expectTop(List<Effort> goals, String top) {
      expect(_show(SetGoals.each(goals).target), top);
      expect(_show(SetGoals.each([...goals.reversed]).target), top);
    }

    expectTop([_kilos(80, 6), _kilos(80, 8)], '80000 8 null');
    expectTop([const Effort(reps: 20), _kilos(5, 1)], '5000 1 null');
    expectTop([const Effort(reps: 12), const Effort(reps: 15)], 'null 15 null');
    expectTop([
      const Effort(seconds: 40),
      const Effort(seconds: 30),
    ], 'null null 40');
    expectTop([const Effort(), const Effort(reps: 1)], 'null 1 null');
  });

  test('fewer sets lose the last ones, more go on like the last one', () {
    expect(_all(pyramid.withSets(5)), [
      '60000 12 null',
      '80000 8 null',
      '70000 10 null',
      '70000 10 null',
      '70000 10 null',
      '= 80000 8 null',
    ]);
    expect(_all(pyramid.withSets(2)).last, '= 80000 8 null');
    final one = pyramid.withSets(1);
    expect((one.differ, _all(one).last), (false, '= 60000 12 null'));
    expect(pyramid.withSets(3).isSameAs(pyramid), isTrue);
  });

  test('a new single number goes only to the sets that had the old one', () {
    final goals = SetGoals.each([_kilos(60, 12), _kilos(80, 8), _kilos(80, 8)]);
    expect(_all(goals.changedTo(sets: 4, target: _kilos(85, 6))), [
      '60000 12 null',
      '85000 6 null',
      '85000 6 null',
      '85000 6 null',
      '= 85000 6 null',
    ]);
    // Lower than another set: then that one is the heaviest.
    expect(
      _all(pyramid.changedTo(sets: 3, target: _kilos(50, 8))).last,
      '= 70000 10 null',
    );
    final same = SetGoals.same(3, _kilos(80, 8));
    expect(_all(same.changedTo(sets: 2, target: _kilos(85, 8))), [
      '85000 8 null',
      '85000 8 null',
      '= 85000 8 null',
    ]);
  });

  test('whatever rows there are, every set has a goal', () {
    SetGoal row(int place, int kilos) => SetGoal('x', place, _kilos(kilos, 8));
    final holes = SetGoals.stored(3, _kilos(80, 8), [row(2, 60), row(9, 200)]);
    expect(_all(holes), [
      '80000 8 null',
      '60000 8 null',
      '80000 8 null',
      '= 80000 8 null',
    ]);
    expect(SetGoals.stored(2, _kilos(80, 8), [row(3, 60)]).differ, isFalse);
    expect(SetGoals.stored(1, _kilos(80, 8), [row(1, 80)]).differ, isFalse);
    // Too many to count one by one.
    final many = SetGoals.stored(1 << 60, _kilos(80, 8), const []);
    expect(many.isSameAs(SetGoals.same(1 << 60, _kilos(80, 8))), isTrue);
    expect(many.of(1 << 59).reps, 8);
  });

  test('for any goals: stored and read back they are the same', () {
    final random = Random(59);
    for (var round = 0; round < 500; round++) {
      final each = [
        for (var i = random.nextInt(6); i >= 0; i--)
          _kilos(random.nextInt(4), 1 + random.nextInt(3)),
      ];
      final goals = SetGoals.each(each);
      final back = SetGoals.stored(goals.sets, goals.target, [
        for (final MapEntry(:key, :value) in goals.own.entries)
          SetGoal('x', key, value),
      ]);
      expect(_all(back), _all(goals));
      expect(back.isSameAs(goals), isTrue);
      expect([..._all(goals)]..removeLast(), [
        for (final it in each) _show(it),
      ]);
      expect(
        each.every((it) => it.weightGrams! <= goals.target.weightGrams!),
        isTrue,
      );
    }
  });
}
