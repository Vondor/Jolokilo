// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/day.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/progress/too_much.dart';
import 'package:jolokilo/domain/progress/trend.dart';

import '../muscles/samples.dart';

final _now = noon('2026-12-29');

/// [weeks] weeks up to today, twice each, the newest first.
List<TrainedWorkout> _weeks(
  List<int> weeks, {
  KnownExercise? exercise,
  bool isDeleted = false,
}) => [
  for (final (ago, count) in weeks.indexed)
    for (final (day, part) in [(1, count ~/ 2), (4, count - count ~/ 2)])
      if (part > 0)
        workout(noon(dayAfter('2026-12-29', -7 * ago - day)), [
          done(exercise ?? bench, sets(part)),
        ], isDeleted: isDeleted),
];

/// A real trend from the real rules: weights in kilos, twice a week.
Trend _trend(double perWorkout) => trendOf(
  valuesOfDone([
    for (var i = 0; i < 24; i++)
      (
        workoutId: 'w$i',
        started: noon(dayAfter('2026-12-29', -1 - (23 - i) * 4)),
        kind: ExerciseKind.weightAndReps,
        done: [
          Effort(
            weightGrams: (100000 + perWorkout * i * 1000).round(),
            reps: 5,
          ),
        ],
        planId: null,
        place: 0,
      ),
  ], now: _now),
  now: _now,
  moreIsStronger: true,
);

final _falling = _trend(-1);
final _fallingLess = _trend(-0.5);
final _rising = _trend(1);
final _flat = _trend(0);

ProgressAnswer _answer(
  String answer, {
  required int daysAgo,
  TrainedMuscle muscle = TrainedMuscle.chest,
}) {
  final asked = noon(dayAfter('2026-12-29', -daysAgo));
  return ProgressAnswer(
    id: '$answer $daysAgo $muscle',
    muscle: muscle,
    question: tooMuchQuestion,
    answer: answer,
    asked: asked,
    askAgainDay: dayAfter(asked.day, restingAfter(answer)),
  );
}

TooMuch? _hint(
  List<TrainedWorkout> workouts, {
  Map<String, Trend>? trends,
  MuscleLimits limits = const MuscleLimits(),
  bool Function(KnownExercise)? isCareful,
  List<KnownExercise> tested = const [],
  List<ProgressAnswer> answers = const [],
  Moment? now,
}) => maybeTooMuch(
  workouts,
  limits,
  trends: trends ?? {'bench': _falling},
  isCareful: isCareful ?? (_) => false,
  tested: tested,
  answers: answers,
  now: now ?? _now,
);

void main() {
  final often = _weeks(const [24, 24, 24, 24]);

  test('the trends of this test are what they are called', () {
    expect(_falling.state, TrendState.falling);
    expect(_fallingLess.state, TrendState.falling);
    expect(_falling.percent, lessThan(_fallingLess.percent));
    expect(_rising.state, TrendState.rising);
    expect(_flat.state, TrendState.flat);
  });

  test('many sets and falling numbers together', () {
    final hint = _hint(often)!;
    expect(hint.muscle, TrainedMuscle.chest);
    expect(hint.sets.hundredths, 2400);
    expect(hint.exercise.id, 'bench');
    expect(hint.weeks, 13);
  });

  test('neither of them alone', () {
    expect(_hint(often, trends: {'bench': _flat}), isNull);
    expect(_hint(often, trends: {}), isNull);
    expect(_hint(_weeks(const [20, 20, 20, 20])), isNull);
  });

  test('one full week does not decide, nor does one that is over', () {
    expect(_hint(_weeks(const [24])), isNull);
    expect(_hint(_weeks(const [24, 18, 18, 18])), isNull);
    expect(_hint(_weeks(const [24, 20, 20, 18])), isNotNull);
    // Slowed down already.
    expect(_hint(_weeks(const [12, 30, 30, 30])), isNull);
  });

  test('the own limits count, also for a single muscle', () {
    final high = MuscleLimits(
      forAll: SetLimits.of(enoughFrom: 10, enoughUpTo: 24)!,
    );
    final low = MuscleLimits(
      forAll: high.forAll,
      forOne: {
        TrainedMuscle.chest: SetLimits.of(enoughFrom: 5, enoughUpTo: 9)!,
      },
    );
    expect(_hint(often, limits: high), isNull);
    expect(_hint(_weeks(const [10, 10, 10, 10])), isNull);
    expect(_hint(_weeks(const [10, 10, 10, 10]), limits: low), isNotNull);
  });

  test('only its main muscle: the triceps only helps', () {
    final all = _weeks(const [60, 60, 60, 60]);
    expect(
      musclesOverLimit(all, const MuscleLimits(), now: _now),
      contains(TrainedMuscle.triceps),
    );
    expect(_hint(all)!.muscle, TrainedMuscle.chest);
    expect(_hint(all, answers: [_answer('fine', daysAgo: 10)]), isNull);
  });

  test(
    'another exercise for the muscle that gets stronger speaks against it',
    () {
      final both = [
        ...often,
        ..._weeks(const [2, 2], exercise: incline),
      ];
      expect(
        _hint(both, trends: {'bench': _falling, 'incline': _flat}),
        isNotNull,
      );
      expect(
        _hint(both, trends: {'bench': _falling, 'incline': _rising}),
        isNull,
      );
      final most = _hint(
        both,
        trends: {'bench': _fallingLess, 'incline': _falling},
      );
      expect(most!.exercise.id, 'incline');
    },
  );

  test('silent where something hurts', () {
    expect(_hint(often, isCareful: (it) => it.id == 'bench'), isNull);
    expect(_hint(often, isCareful: (it) => it.id == 'squat'), isNotNull);
  });

  test('silent while a test runs on an exercise that trains the muscle', () {
    expect(_hint(often, tested: [bench]), isNull);
    // Another one for the chest, also if it only helps there.
    expect(_hint(often, tested: [incline]), isNull);
    expect(
      _hint(
        often,
        tested: [
          known('dips', {TrainedMuscle.chest: MuscleRole.helping}),
        ],
      ),
      isNull,
    );
    // Light work counts for no muscle.
    expect(
      _hint(
        often,
        tested: [
          squat,
          known('plank', {TrainedMuscle.chest: MuscleRole.light}),
        ],
      ),
      isNotNull,
    );
  });

  test('the bin and the future do not count', () {
    expect(_hint(_weeks(const [24, 24, 24, 24], isDeleted: true)), isNull);
    expect(_hint(often, now: noon('2026-11-20')), isNull);
  });

  group('how often', () {
    test('three months after "I am fine with this", for this muscle', () {
      expect(_hint(often, answers: [_answer('fine', daysAgo: 0)]), isNull);
      expect(_hint(often, answers: [_answer('fine', daysAgo: 90)]), isNull);
      expect(_hint(often, answers: [_answer('fine', daysAgo: 91)]), isNotNull);
    });

    test('six weeks after a lighter week, also one that ended early', () {
      for (final it in [answerLighterWeek, answerLighterWeekEnded]) {
        expect(_hint(often, answers: [_answer(it, daysAgo: 41)]), isNull);
        expect(_hint(often, answers: [_answer(it, daysAgo: 42)]), isNotNull);
      }
    });

    test('a week after an answer about another muscle', () {
      ProgressAnswer legs(int days) =>
          _answer('fine', daysAgo: days, muscle: TrainedMuscle.glutes);
      expect(_hint(often, answers: [legs(6)]), isNull);
      expect(_hint(often, answers: [legs(7)]), isNotNull);
    });

    test('an answer from a clock that was ahead does not silence it', () {
      expect(
        _hint(often, answers: [_answer('fine', daysAgo: -300)]),
        isNotNull,
      );
    });
  });

  test('a lighter week lasts seven days with today', () {
    LighterWeek? on(List<ProgressAnswer> answers) =>
        lighterWeekNow(answers, now: _now);
    final first = on([_answer(answerLighterWeek, daysAgo: 0)])!;
    expect(first.muscle, TrainedMuscle.chest);
    expect(first.lastDay, '2027-01-04');
    expect(on([_answer(answerLighterWeek, daysAgo: 6)]), isNotNull);
    expect(on([_answer(answerLighterWeek, daysAgo: 7)]), isNull);
    expect(on([_answer(answerLighterWeek, daysAgo: -1)]), isNull);
    expect(on([_answer(answerLighterWeekEnded, daysAgo: 0)]), isNull);
    expect(on([_answer('fine', daysAgo: 0)]), isNull);
  });

  test('half the sets, rounded up, of the exercises that train it most', () {
    final lighter = lighterWeekIn([
      plan('Push', [(bench, 5), (incline, 1), (squat, 4)]),
      plan('Never', [(bench, 4)], times: 0),
    ], TrainedMuscle.chest);
    expect(
      [for (final it in lighter) (it.exercise.id, it.sets, it.lighterSets)],
      [('bench', 5, 3), ('incline', 1, 1)],
    );
    expect(
      lighterWeekIn([
        plan('Push', [(bench, 5)]),
      ], TrainedMuscle.triceps),
      isEmpty,
    );
  });
}
