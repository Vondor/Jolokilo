// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/questions.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import 'made_up_people.dart';

Trend _trend(
  double Function(int day) weight, {
  int reps = 8,
  bool moreIsStronger = true,
}) => trendOf(
  valuesOf([
    for (var day = 2; day <= 90; day += 4)
      workoutOn(day, [kilos(weight(day), reps)]),
  ], now: onDay(90)),
  now: onDay(90),
  moreIsStronger: moreIsStronger,
);

final _flat = _trend((_) => 80);
final _fallingABit = _trend((day) => 80 - day / 10);
final _fallingMuch = _trend((day) => 80 - day / 5);

AskedExercise _asked(
  String id,
  Trend trend, {
  List<ProgressTest> tests = const [],
  List<ProgressAnswer> answers = const [],
  bool isCareful = false,
  bool hasManySets = false,
}) => AskedExercise(
  exerciseId: id,
  trend: trend,
  tests: tests,
  answers: answers,
  isCareful: isCareful,
  hasManySets: hasManySets,
);

ProgressTest _test(
  int start, {
  bool isOver = false,
  ProgressChange change = ProgressChange.moreSets,
}) => ProgressTest(
  id: 't',
  exerciseId: 'a',
  change: change.stored,
  started: onDay(start),
  endsDay: onDay(start + 56).day,
  ended: isOver ? onDay(start + 56) : null,
);

ProgressAnswer _answer(
  QuestionKind kind, {
  int asked = 60,
  int? again,
  WeakerReason? reason,
}) => ProgressAnswer(
  id: 'x',
  question: kind.stored,
  asked: onDay(asked),
  answer: reason?.stored,
  askAgainDay: again == null ? null : onDay(again).day,
);

ProgressQuestion? _question(List<AskedExercise> exercises) =>
    questionAfterWorkout(exercises, now: onDay(90));

void main() {
  test('one question: a finished test, then the largest fall, then flat', () {
    expect(_flat.state, TrendState.flat);
    expect(_fallingABit.state, TrendState.falling);
    final flat = _asked('flat', _flat);
    final bit = _asked('bit', _fallingABit);
    final much = _asked('much', _fallingMuch);
    final tested = _asked('tested', _flat, tests: [_test(34)]);
    var question = _question([flat, bit, much, tested])!;
    expect(question.kind, QuestionKind.testResult);
    expect(question.exercise, tested);
    question = _question([flat, bit, much])!;
    expect(question.kind, QuestionKind.whyWeaker);
    expect(question.exercise, much);
    question = _question([flat, _asked('second', _flat)])!;
    expect(question.kind, QuestionKind.tryChange);
    expect(question.exercise, flat);
    expect(_question([]), isNull);
    expect(_question([_asked('up', _trend((day) => 80 + day / 5))]), isNull);
  });

  test('during a test no other change is suggested, but a fall is asked', () {
    expect(
      _question([
        _asked('a', _flat, tests: [_test(40)]),
      ]),
      isNull,
    );
    expect(
      _question([
        _asked('a', _fallingMuch, tests: [_test(40)]),
      ])!.kind,
      QuestionKind.whyWeaker,
    );
  });

  test('the result of a test can be put off', () {
    ProgressQuestion? after(int again) => _question([
      _asked(
        'a',
        _flat,
        tests: [_test(30)],
        answers: [_answer(QuestionKind.testResult, asked: 86, again: again)],
      ),
    ]);
    expect(after(93), isNull);
    expect(after(90)!.kind, QuestionKind.testResult);
  });

  test('after a test the next suggestion waits for new workouts', () {
    ProgressQuestion? after(int start) => _question([
      _asked('a', _flat, tests: [_test(start, isOver: true)]),
    ]);
    // It ended on day 56 after its start; today is day 90.
    expect(after(-7), isNull);
    expect(after(-8), isNotNull);
  });

  test('a fall is passed over as long as nothing can ask about it', () {
    final question = questionAfterWorkout(
      [_asked('falls', _fallingMuch), _asked('flat', _flat)],
      now: onDay(90),
      asksWhyWeaker: false,
    )!;
    expect(question.kind, QuestionKind.tryChange);
  });

  test('an answered question rests until its day, or for good', () {
    ProgressQuestion? after(int? again) => _question([
      _asked(
        'a',
        _flat,
        answers: [
          _answer(QuestionKind.tryChange, asked: 20, again: 30),
          _answer(QuestionKind.tryChange, again: again),
        ],
      ),
    ]);
    expect(after(91), isNull);
    expect(after(90), isNotNull);
    expect(after(null), isNull);
    // The answer to another question does not count.
    expect(
      _question([
        _asked('a', _flat, answers: [_answer(QuestionKind.whyWeaker)]),
      ]),
      isNotNull,
    );
  });

  test('an answer given while the clock was ahead does not silence', () {
    ProgressQuestion? after(int? again) => _question([
      _asked(
        'a',
        _fallingMuch,
        answers: [_answer(QuestionKind.whyWeaker, asked: 900, again: again)],
      ),
    ]);
    expect(after(942), isNotNull);
    // But "never again" is meant, whatever the clock said.
    expect(after(null), isNull);
    // And what was answered before with the right clock still rests.
    expect(
      _question([
        _asked(
          'a',
          _fallingMuch,
          answers: [
            _answer(QuestionKind.whyWeaker, again: 102),
            _answer(QuestionKind.whyWeaker, asked: 900, again: 942),
          ],
        ),
      ]),
      isNull,
    );
  });

  test('a test started while the clock was ahead does not block', () {
    ProgressQuestion? during(int start) => _question([
      _asked('a', _flat, tests: [_test(start)]),
    ]);
    expect(during(900)!.kind, QuestionKind.tryChange);
    expect(during(60), isNull);
    // An hour ago or a day ahead: the border is now.
    expect(during(90), isNull);
    expect(during(91), isNotNull);
  });

  test('with help nothing is asked and nothing suggested', () {
    for (final weight in <double Function(int)>[
      (day) => 80 - day / 5,
      (_) => 80,
    ]) {
      expect(
        _question([_asked('a', _trend(weight, moreIsStronger: false))]),
        isNull,
      );
    }
  });

  test('what may be suggested', () {
    expect(changesToTry(_asked('a', _flat)), [
      ProgressChange.moreSets,
      ProgressChange.moreWeight,
      ProgressChange.fewerSets,
    ]);
    expect(
      changesToTry(_asked('a', _flat, hasManySets: true)).first,
      ProgressChange.fewerSets,
    );
    expect(
      changesToTry(_asked('a', _flat, hasManySets: true)),
      isNot(contains(ProgressChange.moreSets)),
    );
    expect(
      changesToTry(_asked('a', _flat, tests: [_test(0, isOver: true)])).last,
      ProgressChange.moreSets,
    );
    // 0 kg is the own body: a little more of nothing is no suggestion.
    expect(
      changesToTry(_asked('a', _trend((_) => 0))),
      isNot(contains(ProgressChange.moreWeight)),
    );
    // Long sets stay long sets.
    expect(
      changesToTry(_asked('a', _trend((_) => 20, reps: 25))),
      isNot(contains(ProgressChange.moreWeight)),
    );
  });

  test('nothing is suggested for what hurts', () {
    final careful = _asked('a', _flat, isCareful: true);
    expect(changesToTry(careful), isEmpty);
    expect(_question([careful, _asked('b', _flat)])!.exercise.exerciseId, 'b');
  });

  test('a lighter week only for a fall that nothing else explains', () {
    expect(WeakerReason.values.where((it) => it.maySuggestLighterWeek), [
      WeakerReason.sleepStressFood,
      WeakerReason.unknown,
    ]);
  });

  test('a fall on purpose starts afresh', () {
    expect(countFromDay(const [], now: onDay(90)), isNull);
    expect(
      countFromDay([
        _answer(
          QuestionKind.whyWeaker,
          asked: 70,
          reason: WeakerReason.onPurpose,
        ),
        _answer(
          QuestionKind.whyWeaker,
          asked: 40,
          reason: WeakerReason.illOrBreak,
        ),
        _answer(QuestionKind.whyWeaker, asked: 80, reason: WeakerReason.pain),
        // The phone's clock was ahead.
        _answer(
          QuestionKind.whyWeaker,
          asked: 900,
          reason: WeakerReason.onPurpose,
        ),
      ], now: onDay(90)),
      onDay(70).day,
    );
  });
}
