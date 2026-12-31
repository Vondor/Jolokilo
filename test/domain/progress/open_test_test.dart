// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/open_test.dart';
import 'package:jolokilo/domain/progress/questions.dart';
import 'package:jolokilo/domain/progress/test_result.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';

import 'made_up_people.dart';

ProgressTest _test(
  int start, {
  String id = 'a',
  bool isEnded = false,
  ProgressChange change = ProgressChange.moreSets,
  int setsAfter = 4,
  Effort? after,
}) => ProgressTest(
  id: id,
  exerciseId: 'x',
  change: change.stored,
  setsBefore: 3,
  before: kilos(80, 8),
  setsAfter: setsAfter,
  after: after ?? kilos(80, 8),
  started: onDay(start),
  endsDay: endOfTest(onDay(start).day),
  ended: isEnded ? onDay(start + 60) : null,
);

/// Twice a week for 16 weeks; the test starts on day 56.
TestReview _review({
  int setsNow = 4,
  double kilosNow = 90,
  bool Function(int day) isAway = _never,
  ProgressChange change = ProgressChange.moreSets,
}) => TestReview(
  OpenTest.of([_test(56, change: change)], now: onDay(112))!,
  all: valuesOf([
    for (var day = 0; day <= 112; day += 4)
      if (!isAway(day))
        workoutOn(
          day,
          List.filled(
            day <= 56 ? 3 : setsNow,
            kilos(day <= 56 ? 80 : kilosNow, 8 - day % 3 ~/ 2),
          ),
        ),
  ], now: onDay(112)),
  moreIsStronger: true,
);

bool _never(int day) => false;

void main() {
  test('the records of one start are one test', () {
    final test = OpenTest.of([
      _test(10, isEnded: true),
      _test(40),
      _test(40, id: 'b'),
      // The phone's clock was ahead.
      _test(400, id: 'c'),
    ], now: onDay(60))!;
    expect(test.records.map((it) => it.id), ['a', 'b']);
    expect(test.isOver(onDay(95)), isFalse);
    expect(test.isOver(onDay(96)), isTrue);
    expect(OpenTest.of([_test(10, isEnded: true)], now: onDay(90)), isNull);
  });

  test('what the user changed since is not put back', () {
    final sets = _test(0);
    expect(sets.isStillIn(SetGoals.same(4, kilos(80, 8))), isTrue);
    // Another weight has nothing to do with the sets.
    expect(sets.isStillIn(SetGoals.same(4, kilos(85, 8))), isTrue);
    expect(sets.isStillIn(SetGoals.same(5, kilos(80, 8))), isFalse);
    expect((sets.setsBack, sets.effortBack), (3, null));
    final weight = _test(0, setsAfter: 3, after: kilos(82.5, 8));
    expect(weight.isStillIn(SetGoals.same(6, kilos(82.5, 8))), isTrue);
    expect(weight.isStillIn(SetGoals.same(3, kilos(85, 8))), isFalse);
    expect(weight.setsBack, isNull);
    // The same number of sets and the same heaviest one, but not the same.
    final own = SetGoals.each([
      kilos(60, 12),
      kilos(80, 8),
      kilos(82.5, 8),
      kilos(82.5, 8),
    ]);
    expect(own.target.isSameAs(kilos(82.5, 8)), isTrue);
    expect((weight.isStillIn(own), sets.isStillIn(own)), (false, false));
    expect((weight.isAllOf(own), sets.isAllOf(own)), (false, false));
    expect(sets.isAllOf(SetGoals.same(4, kilos(80, 8))), isTrue);
    expect(weight.effortBack!.weightGrams, 80000);
  });

  test('before and after, and whether the change was made at all', () {
    final done = _review();
    expect(done.result.outcome, TestOutcome.better);
    expect(done.result.doubt, isNull);
    expect((done.setsBefore, done.setsNow, done.wasTried), (3, 4, true));
    expect(_review(setsNow: 3).wasTried, isFalse);
    expect(_review(setsNow: 3).result.outcome, TestOutcome.better);
    expect(_review(change: ProgressChange.fewerSets).wasTried, isFalse);
    expect(
      _review(setsNow: 2, change: ProgressChange.fewerSets).wasTried,
      isTrue,
    );
    expect(_review(change: ProgressChange.moreWeight).wasTried, isTrue);
  });

  test('why nothing can be told', () {
    expect(_review(kilosNow: 80).result.doubt, TestDoubt.tooClose);
    // Three weeks away in the middle, or never back.
    expect(
      _review(isAway: (day) => day > 60 && day < 84).result.doubt,
      TestDoubt.pause,
    );
    final gone = _review(isAway: (day) => day > 60);
    expect(gone.result.doubt, TestDoubt.pause);
    expect(gone.setsNow, isNull);
    expect(
      _review(isAway: (day) => day > 56 && day % 16 != 0).result.doubt,
      TestDoubt.workouts,
    );
  });
}
