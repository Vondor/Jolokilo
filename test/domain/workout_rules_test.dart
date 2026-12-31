// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';
import 'package:jolokilo/domain/workout/times.dart';
import 'package:jolokilo/domain/workout/warmups.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';

final _today = DateTime.utc(2026, 12, 29, 17);
final _before = DateTime.utc(2026, 12, 24, 17);

Moment _at(DateTime time) => Moment(time, offsetMinutes: 60);

/// `80x8` is 80 kg and 8 repetitions. `w` behind it: the user called it a
/// warm-up, `n`: called it none.
Effort _effort(String text) {
  final parts = text.split('x');
  return Effort(
    weightGrams: (double.parse(parts[0]) * 1000).round(),
    reps: int.parse(parts[1]),
  );
}

List<LoggedSet> _sets(
  List<String> texts,
  DateTime start, {
  List<bool> Function(List<LoggedSet> sets) warmups = computeWarmups,
}) {
  final sets = [
    for (final (index, text) in texts.indexed)
      LoggedSet(
        id: '$start $index',
        workoutExerciseId: 'we',
        position: index + 1,
        done: _effort(text.replaceAll(RegExp('[wn]'), '')),
        warmupByUser: text.endsWith('w')
            ? true
            : text.endsWith('n')
            ? false
            : null,
        logged: _at(start.add(Duration(minutes: 3 * index))),
      ),
  ];
  // As the service stores them.
  return [
    for (final (index, isWarmup) in warmups(sets).indexed)
      LoggedSet(
        id: sets[index].id,
        workoutExerciseId: 'we',
        position: index + 1,
        done: sets[index].done,
        warmupByUser: sets[index].warmupByUser,
        isWarmup: isWarmup,
        logged: sets[index].logged,
      ),
  ];
}

Workout _workout(DateTime start) => Workout(
  id: '$start',
  planId: null,
  folderId: null,
  planName: 'Push',
  folderName: null,
  started: _at(start),
);

ExerciseView _view(
  List<String> today, {
  List<String> lastTime = const [],
  Effort? plan,
  DateTime? planChanged,
  int sets = 4,
  ExerciseKind kind = ExerciseKind.weightAndReps,
  String id = 'we',
  bool isFinished = false,
  bool isElsewhere = false,
}) {
  final exercise = WorkoutExercise(
    id: id,
    workoutId: 'w',
    exerciseId: 'bench_press',
    exerciseName: 'Bench press',
    kind: kind,
    position: 0,
    planned: plan == null
        ? null
        : PlannedCopy(
            sets: sets,
            target: plan,
            restSeconds: 120,
            numbersChanged: planChanged,
          ),
  );
  final goals = plan == null ? null : SetGoals.same(sets, plan);
  List<LoggedSet> stored(
    List<String> texts,
    DateTime start,
    LastTime? before, {
    required bool isFinished,
  }) => _sets(
    texts,
    start,
    warmups: (it) => warmupsOf(
      it,
      exercise: exercise,
      lastTime: before,
      goals: goals,
      isFinished: isFinished,
    ),
  );
  final before = lastTime.isEmpty
      ? null
      : LastTime(
          _workout(_before),
          exercise,
          stored(lastTime, _before, null, isFinished: true),
          isElsewhere: isElsewhere,
        );
  return ExerciseView(
    exercise,
    muscles: const [],
    allSets: stored(today, _today, before, isFinished: isFinished),
    lastTime: before,
    goals: goals,
  );
}

String _show(Effort it) => [
  ?it.weightGrams,
  ?it.reps,
  ?it.seconds,
  if (it.reps == null) '-',
].join(' ');

void main() {
  test('words at the edges', () {
    expect(
      [
        for (final reps in [null, 0, 1, 6, 7, 20, 21, 100]) SetWord.of(reps),
      ],
      [
        null,
        null,
        SetWord.maxStrength,
        SetWord.maxStrength,
        SetWord.muscleBuilding,
        SetWord.muscleBuilding,
        SetWord.endurance,
        SetWord.endurance,
      ],
    );
  });

  test('what can be stored as a set', () {
    const whole = {
      ExerciseKind.weightAndReps: Effort(weightGrams: 0, reps: 1),
      ExerciseKind.reps: Effort(reps: 12),
      ExerciseKind.seconds: Effort(seconds: 40),
    };
    for (final kind in ExerciseKind.values) {
      for (final MapEntry(key: other, value: effort) in whole.entries) {
        expect(effort.isWholeSetOf(kind), kind == other);
      }
      expect(const Effort().isWholeSetOf(kind), isFalse);
      expect(
        const Effort(weightGrams: 1, reps: 0, seconds: 0).isWholeSetOf(kind),
        isFalse,
      );
    }
    expect(
      const Effort(
        weightGrams: -1,
        reps: 8,
      ).isWholeSetOf(ExerciseKind.weightAndReps),
      isFalse,
    );
  });

  group('better than last time', () {
    test('one set', () {
      const cases = {
        ('82.5x8', '80x8'): true,
        ('80x9', '80x8'): true,
        ('82.5x9', '80x8'): true,
        ('80x8', '80x8'): false,
        ('82.5x7', '80x8'): false,
        ('77.5x12', '80x8'): false,
        ('80x7', '80x8'): false,
      };
      for (final MapEntry(key: (now, before), value: isBetter)
          in cases.entries) {
        expect(
          _effort(now).isBetterThan(_effort(before)),
          isBetter,
          reason: '$now after $before',
        );
      }
      expect(
        const Effort(seconds: 41).isBetterThan(const Effort(seconds: 40)),
        isTrue,
      );
      expect(
        const Effort(reps: 12).isBetterThan(const Effort(reps: 12)),
        isFalse,
      );
      // Not comparable.
      expect(
        const Effort(reps: 12).isBetterThan(const Effort(seconds: 5)),
        isFalse,
      );
      expect(_effort('0x12').isBetterThan(const Effort(reps: 8)), isFalse);
    });

    test('one exercise, set by set without warm-ups', () {
      const before = ['40x10', '80x8', '80x8', '80x7'];
      bool isBetter(List<String> today) =>
          _view(today, lastTime: before, isFinished: true).isBetter;
      expect(isBetter(['82.5x8', '82.5x8', '82.5x6']), isTrue);
      expect(isBetter(['80x8', '80x8', '80x8']), isTrue);
      expect(isBetter(['80x8', '80x8', '80x7']), isFalse);
      expect(isBetter(['80x9', '80x7', '80x7']), isFalse, reason: 'one worse');
      expect(isBetter(['80x9']), isTrue, reason: 'only what both have');
      expect(isBetter(['80x8', '80x8', '80x7', '80x12']), isFalse);
      expect(isBetter(['50x10', '80x8']), isFalse, reason: 'warm-up');
      expect(isBetter([]), isFalse);
      final better = _view(['80x8', '82.5x8'], lastTime: before).betterSet!;
      expect(_show(better.set.done), '82500 8');
      expect(_show(better.lastTime!.done), '80000 8');
      expect(_view(['80x8']).isBetter, isFalse, reason: 'first time');
    });
  });

  group('warm-ups', () {
    List<int> warm(List<String> texts) => [
      for (final (index, set) in _sets(texts, _today).indexed)
        if (set.countsAsWarmup) index + 1,
    ];

    test('are lighter and come before the first heavy set', () {
      expect(warm(['40x10', '70x5', '100x8', '100x8']), [1, 2]);
      expect(warm(['100x8', '60x15', '40x20']), isEmpty);
      expect(warm(['40x10', '100x8', '60x15']), [1]);
      expect(warm(['80x8']), isEmpty);
      expect(warm([]), isEmpty);
    });

    test('80 kg stays a real set after 82.5 kg', () {
      expect(warm(['80x8', '82.5x8']), isEmpty);
    });

    test('exactly 80 percent is heavy, a bit less is not', () {
      expect(warm(['80x8', '100x8']), isEmpty);
      expect(warm(['79.999x8', '100x8']), [1]);
    });

    test('the user wins', () {
      expect(warm(['40x10n', '100x8']), isEmpty);
      expect(warm(['95x1w', '100x8']), [1]);
      expect(warm(['100x8', '100x8w']), [2]);
      // A set called a warm-up doesn't make the others light.
      expect(warm(['60x8', '100x1w', '60x8']), [2]);
      expect(warm(['60x8w', '80x8w']), [1, 2]);
    });

    test('do not exist without weight', () {
      expect(
        computeWarmups([
          for (final reps in [5, 20])
            LoggedSet(
              id: '$reps',
              workoutExerciseId: 'we',
              position: reps,
              done: Effort(reps: reps),
              logged: _at(_today),
            ),
        ]),
        [false, false],
      );
      expect(warm(['0x10', '0x10']), isEmpty);
    });
  });

  group('same again', () {
    void expectNext(ExerciseView view, String numbers, NumbersFrom from) {
      expect(
        '${_show(view.next.numbers)}, ${view.next.from}',
        '$numbers, $from',
      );
    }

    final plan = _effort('80x8');

    test('1: the set before, if the user changed the weight today', () {
      final view = _view(
        ['82.5x6'],
        lastTime: ['80x8', '80x8', '80x7'],
        plan: plan,
        planChanged: _before.add(const Duration(days: 1)),
      );
      expectNext(view, '82500 6', NumbersFrom.today);
      expectNext(
        _view(['70x8'], lastTime: ['80x8', '80x8']),
        '70000 8',
        NumbersFrom.today,
      );
      // Changed in the first set, kept in the second.
      expectNext(
        _view(['82.5x8', '82.5x7'], lastTime: ['80x8', '82.5x8', '85x8']),
        '82500 7',
        NumbersFrom.today,
      );
    });

    test('1: fewer repetitions alone are no other weight', () {
      expectNext(
        _view(['80x6'], lastTime: ['80x8', '80x7'], plan: plan),
        '80000 7',
        NumbersFrom.lastTime,
      );
    });

    test('2: the plan, if its numbers were changed after last time', () {
      final after = _before.add(const Duration(days: 1));
      final changed = _effort('85x5');
      expectNext(
        _view([], lastTime: ['80x8'], plan: changed, planChanged: after),
        '85000 5',
        NumbersFrom.changedPlan,
      );
      // Later sets follow it, too.
      expectNext(
        _view(
          ['85x5'],
          lastTime: ['80x8', '80x8'],
          plan: changed,
          planChanged: after,
        ),
        '85000 5',
        NumbersFrom.changedPlan,
      );
      expectNext(
        _view(
          [],
          lastTime: ['80x8'],
          plan: changed,
          planChanged: _before.subtract(const Duration(days: 1)),
        ),
        '80000 8',
        NumbersFrom.lastTime,
      );
      // Changed right after the last set, still in the gym.
      expectNext(
        _view(
          [],
          lastTime: ['80x8', '80x8'],
          plan: changed,
          planChanged: _before.add(const Duration(minutes: 4)),
        ),
        '85000 5',
        NumbersFrom.changedPlan,
      );
      // Changed between two sets.
      expectNext(
        _view(
          [],
          lastTime: ['80x8', '80x8'],
          plan: changed,
          planChanged: _before.add(const Duration(minutes: 1)),
        ),
        '85000 5',
        NumbersFrom.changedPlan,
      );
      // The weight was taken out of the plan: it only says the repetitions.
      expectNext(
        _view(
          [],
          lastTime: ['80x8'],
          plan: const Effort(reps: 5),
          planChanged: after,
        ),
        '80000 5',
        NumbersFrom.changedPlan,
      );
    });

    test('first time in this plan: its numbers, others only for gaps', () {
      ExerciseView first(
        List<String> today, {
        Effort? plan,
        List<String> elsewhere = const ['100x5', '100x5', '100x4'],
      }) => _view(today, lastTime: elsewhere, plan: plan, isElsewhere: true);
      final light = _effort('60x15');
      expectNext(first([], plan: light), '60000 15', NumbersFrom.plan);
      expect(first([], plan: light).isSameAgain, isFalse);
      // Counts at once: 60 kg is what this plan is about.
      final second = first(['60x15'], plan: light);
      expectNext(second, '60000 15', NumbersFrom.plan);
      expect((second.setsDone, second.isSameAgain), (1, true));
      // The other day is not "last time".
      expect((second.lastTime, second.isFirstInPlan), (null, true));
      expect(first(['105x5'], plan: light).isBetter, isFalse);
      const noWeight = Effort(reps: 12);
      expectNext(first([], plan: noWeight), '100000 12', NumbersFrom.plan);
      expect(first(['40x12'], plan: noWeight).setsDone, 0);
      const rising = ['60x12', '70x10', '80x8'];
      expectNext(
        first(['60x12'], plan: noWeight, elsewhere: rising),
        '70000 12',
        NumbersFrom.plan,
      );
      // Not in the plan at all.
      expectNext(first([]), '100000 5', NumbersFrom.lastTime);
      expect(first([]).lastTime, isNull);
      // Nor is that "the same again": only what was done today is.
      expect(first([]).isSameAgain, isFalse);
      final third = first(['100x5', '100x5']);
      expectNext(third, '100000 4', NumbersFrom.lastTime);
      expect(third.isSameAgain, isFalse);
      expect(first(['100x5']).isSameAgain, isTrue);
    });

    test('3: the same set last time, warm-ups left out', () {
      final before = ['40x10', '80x8', '82.5x8', '85x6'];
      expectNext(
        _view([], lastTime: before, plan: plan),
        '80000 8',
        NumbersFrom.lastTime,
      );
      expectNext(
        _view(['80x8', '82.5x8'], lastTime: before, plan: plan),
        '85000 6',
        NumbersFrom.lastTime,
      );
      // One more set than last time.
      expectNext(
        _view(['80x8', '82.5x8', '85x6'], lastTime: before, plan: plan),
        '85000 6',
        NumbersFrom.lastTime,
      );
    });

    test('4: the plan', () {
      expectNext(_view([], plan: plan), '80000 8', NumbersFrom.plan);
      expectNext(_view(['80x8'], plan: plan), '80000 8', NumbersFrom.plan);
      final noWeight = _view([], plan: const Effort(reps: 8));
      expectNext(noWeight, '8', NumbersFrom.plan);
      expect(noWeight.next.isReady, isFalse);
    });

    test('5: nothing, and after the first set that one', () {
      final view = _view([]);
      expectNext(view, '-', NumbersFrom.user);
      expect(view.next.isReady, isFalse);
      final second = _view(['40x8']);
      expectNext(second, '40000 8', NumbersFrom.today);
      expect(second.next.isReady, isTrue);
      expectNext(
        _view(['40x8'], plan: const Effort(reps: 8)),
        '40000 8',
        NumbersFrom.today,
      );
    });

    test('seconds and repetitions without weight', () {
      ExerciseView plank(int? planned) => _view(
        [],
        kind: ExerciseKind.seconds,
        // A left-over weight in the plan is not offered.
        plan: Effort(weightGrams: 5, seconds: planned),
      );
      expectNext(plank(40), '40 -', NumbersFrom.plan);
      expect(plank(40).next.isReady, isTrue);
      expect(plank(null).next.isReady, isFalse);
    });

    test('a light first set is a warm-up as long as it gets heavier', () {
      final before = ['40x10', '70x5', '100x8', '100x8'];
      void expectWarming(List<String> today, int number, String numbers) {
        final view = _view(today, lastTime: before, plan: plan);
        expect(view.next.number, number, reason: '$today');
        expect(_show(view.next.numbers), numbers, reason: '$today');
        expect(view.next.place, today.length + 1);
      }

      expectWarming([], 1, '100000 8');
      expectWarming(['40x10'], 1, '100000 8');
      expectWarming(['40x10', '70x5'], 1, '100000 8');
      expectWarming(['40x10', '40x10', '70x5'], 1, '100000 8');
      expectWarming(['40x10', '70x5', '100x8'], 2, '100000 8');
      // Trains light today: says so, or stays at the weight.
      expectWarming(['50x8n'], 2, '50000 8');
      expectWarming(['50x8', '50x8'], 3, '50000 8');
    });
  });

  group('pairs with last time', () {
    List<String> pairs(ExerciseView view) => [
      for (final it in view.sets)
        it.lastTime == null ? '-' : _show(it.lastTime!.done),
    ];

    test('the same again is not better, whatever the user marked', () {
      final before = ['60x10n', '70x10', '80x10'];
      final same = _view(
        ['60x10', '70x10', '80x10'],
        lastTime: before,
        plan: _effort('80x10'),
        sets: 3,
      );
      expect(same.isBetter, isFalse);
      expect(same.setsDone, 3);
      expect(same.isDone, isTrue);
      final marked = _view(['60x10w', '70x10', '80x10'], lastTime: before);
      expect(marked.isBetter, isFalse);
      expect(pairs(marked), ['60000 10', '70000 10', '80000 10']);
    });

    test('a raised weight turns no counted set into a warm-up', () {
      final view = _view(
        ['65x12', '82.5x8', '82.5x6'],
        lastTime: ['65x12', '80x8', '80x6'],
      );
      expect(pairs(view), ['65000 12', '80000 8', '80000 6']);
      expect(view.setsDone, 3);
      expect(view.isBetter, isTrue);
      // Also if the user calls it a warm-up.
      final marked = _view(
        ['65x12w', '82.5x8', '82.5x6'],
        lastTime: ['65x12', '80x8', '80x6'],
      );
      expect(marked.isBetter, isTrue);
      expect(_show(marked.betterSet!.lastTime!.done), '80000 8');
    });

    test('more or fewer warm-ups move nothing', () {
      final before = ['40x10', '80x8', '80x7'];
      for (final warmups in [
        <String>[],
        ['40x10'],
        ['45x12'],
        ['20x10', '40x10', '60x5'],
      ]) {
        final better = _view([
          ...warmups,
          '82.5x8',
          '82.5x7',
        ], lastTime: before);
        expect(better.isBetter, isTrue, reason: '$warmups');
        expect(pairs(better).skip(warmups.length), ['80000 8', '80000 7']);
        final same = _view([...warmups, '80x8', '80x7'], lastTime: before);
        expect(same.isBetter, isFalse, reason: '$warmups');
        final worse = _view([...warmups, '80x7', '80x6'], lastTime: before);
        expect(worse.isBetter, isFalse, reason: '$warmups');
      }
      // One more set is not a better one.
      expect(
        _view(['80x8', '80x7', '80x7'], lastTime: before).isBetter,
        isFalse,
      );
    });

    test('a warm-up that became a set that counts can be better', () {
      final view = _view(['65x10', '80x8'], lastTime: ['62.5x10', '80x8']);
      expect(view.sets.first.number, 1);
      expect(view.isBetter, isTrue);
      expect(pairs(view).first, '62500 10');
      // Everything a bit better, and the first one crosses the 80 %.
      final all = _view(
        ['65x10', '80x9', '80x8'],
        lastTime: ['62.5x10', '80x8', '80x7'],
      );
      expect(all.isBetter, isTrue);
      expect(pairs(all), ['62500 10', '80000 7', '80000 8']);
      // Never worse than a warm-up.
      final less = _view(['55x9n', '80x9'], lastTime: ['60x10', '80x8']);
      expect(less.isBetter, isTrue);
    });

    test('a light day is not better than the warm-ups of a heavy one', () {
      for (final (before, today, sets) in [
        (
          ['40x10', '60x5', '100x5', '100x5', '100x5'],
          ['60x15', '60x15', '60x15', '60x15'],
          4,
        ),
        (['40x10', '100x10', '100x10', '100x10'], ['60x10'], 3),
        (['40x10', '60x5', '100x5', '100x5', '100x5'], ['50x10', '50x10'], 3),
        // Only a little lighter, but not better either.
        (
          ['40x10', '75x5', '100x5', '100x5', '100x5'],
          ['82.5x12', '82.5x12', '82.5x12'],
          3,
        ),
      ]) {
        final view = _view(
          today,
          lastTime: before,
          sets: sets,
          isFinished: true,
        );
        expect(view.setsDone, today.length);
        expect(view.isBetter, isFalse, reason: '$today after $before');
        expect(view.betterSet, isNull);
      }
    });

    test('random heavy and light plans in turn are never better', () {
      final random = Random(9);
      for (var round = 0; round < 20000; round++) {
        final weight = 40 + 2.5 * random.nextInt(41);
        final reps = 3 + random.nextInt(6);
        // From half of the heavy weight to just below it, more repetitions.
        final least = (weight / 5).ceil();
        final most = (weight / 2.5).round() - 1;
        final less = 2.5 * (least + random.nextInt(most - least + 1));
        final heavy = [
          for (final share in [0.4, 0.6, 0.75])
            if (random.nextBool())
              '${(weight * share / 2.5).round() * 2.5}'
                  'x${1 + random.nextInt(reps)}',
          for (var i = random.nextInt(5); i >= 0; i--) '${weight}x$reps',
        ];
        final light = [
          for (var i = random.nextInt(5); i >= 0; i--)
            '${less}x${reps + 4 + random.nextInt(10)}',
        ];
        for (final (today, before) in [(light, heavy), (heavy, light)]) {
          final view = _view(
            today,
            lastTime: before,
            plan: _effort(today.last),
            isFinished: random.nextBool(),
          );
          expect(view.isBetter, isFalse, reason: '$today after $before');
        }
      }
    });

    test('random workouts: the same is never better, one raised always', () {
      final random = Random(29);
      String mark() => ['', '', '', 'w', 'n'][random.nextInt(5)];
      var raisedOnes = 0;
      for (var round = 0; round < 20000; round++) {
        final numbers = [
          for (var i = random.nextInt(6); i >= 0; i--)
            (20 + 2.5 * random.nextInt(33), 1 + random.nextInt(20)),
        ];
        List<String> marked(List<(double, int)> sets) => [
          for (final (weight, reps) in sets) '${weight}x$reps${mark()}',
        ];
        final before = marked(numbers);
        ExerciseView view(List<String> today) => _view(
          today,
          lastTime: before,
          plan: _effort('80x8'),
          sets: 1 + random.nextInt(5),
          isFinished: random.nextBool(),
        );
        final same = view(marked(numbers));
        if (same.lastTime!.sets.isEmpty) continue;
        expect(same.isBetter, isFalse, reason: '$before, the same again');

        final index = random.nextInt(numbers.length);
        final (weight, reps) = numbers[index];
        final raised = [...numbers];
        raised[index] = random.nextBool()
            ? (weight + 2.5 * (1 + random.nextInt(8)), reps)
            : (weight, reps + 1 + random.nextInt(5));
        final today = marked(raised);
        final better = view(today);
        // The one exception: a warm-up on both days.
        final isWarmup =
            better.sets[index].isWarmup &&
            better.lastTime!.allSets[index].countsAsWarmup;
        expect(better.isBetter, !isWarmup, reason: '$today after $before');
        if (!isWarmup) raisedOnes++;
      }
      expect(raisedOnes, greaterThan(10000));
    });
  });

  group('days that are not the usual one', () {
    List<int> warm(ExerciseView view) => [
      for (final (index, set) in view.sets.indexed)
        if (set.isWarmup) index + 1,
    ];
    final heavy = ['100x8', '100x8', '100x8'];
    ExerciseView day(
      List<String> today, {
      List<String>? before,
      bool isFinished = false,
    }) => _view(
      today,
      lastTime: before ?? heavy,
      plan: _effort('100x8'),
      sets: 3,
      isFinished: isFinished,
    );

    test('rising sets are offered again and all count', () {
      const rising = ['60x12', '70x10', '80x8'];
      // The first week, there is nothing to compare with.
      expect(warm(day(rising, before: [])), [1]);
      expect(warm(day(rising, before: [], isFinished: true)), isEmpty);
      for (var done = 0; done < 3; done++) {
        final view = day([...rising.take(done)], before: rising);
        expect(view.next.number, done + 1);
        expect(_show(view.next.numbers), _show(_effort(rising[done])));
      }
      expect(day(rising, before: rising).isDone, isTrue);
      final more = day(['62.5x12', '72.5x10', '82.5x8'], before: rising);
      expect(more.setsDone, 3);
      expect(more.isBetter, isTrue);
    });

    test('only as many as planned, each heavier, none too light', () {
      for (final (sets, warmups) in [
        (['40x10', '80x8', '80x8'], [1]),
        (['40x10', '70x5', '100x8'], [1, 2]),
        (['60x10', '70x5', '80x8', '90x8'], [1, 2]),
        (['20x10w', '60x12', '70x10', '80x8'], [1]),
      ]) {
        final view = day(sets, before: [], isFinished: true);
        expect(warm(view), warmups, reason: '$sets');
      }
    });

    test('warming up as usual after rising sets', () {
      final view = day(
        ['20x10', '60x12', '70x10', '80x8'],
        before: ['60x12', '70x10', '80x8'],
      );
      expect(warm(view), [1]);
      // Much heavier than then: a warm-up again.
      expect(
        warm(day(['50x10', '75x5', '100x5'], before: ['50x8', '55x8', '60x8'])),
        [1, 2],
      );
    });

    test('a light day counts', () {
      expect(day(['50x10', '55x10']).next.number, 1);
      final light = day(['50x10', '55x10', '60x10']);
      expect(light.setsDone, 3);
      expect(light.isDone, isTrue);
      expect(_show(light.next.numbers), '60000 10');
      // It stays that way with a heavier one.
      expect(day(['50x10', '50x10', '55x10']).setsDone, 3);
      expect(day(['30x10', '30x10', '30x10']).setsDone, 3);
      expect(day(['50x10n', '55x10']).setsDone, 2);
    });

    test('the empty bar twice is still a warm-up', () {
      for (final today in [
        ['20x10', '20x10'],
        ['20x10', '20x10', '40x8'],
        ['20x10', '20x10', '40x8', '60x5', '75x3'],
      ]) {
        final view = day(today);
        expect(view.setsDone, 0, reason: '$today');
        expect(_show(view.next.numbers), '100000 8');
      }
      expect(day(['20x10', '20x10', '40x8', '60x5', '100x8']).setsDone, 1);
    });

    test('left while warming up: nothing counts', () {
      expect(day(['20x10', '40x10'], isFinished: true).setsDone, 0);
      // A workout with light weights is not lost.
      expect(day(['50x8'], isFinished: true).setsDone, 1);
      expect(day(['60x15', '65x12'], isFinished: true).setsDone, 2);
      expect(day(['20x10', '40x10', '100x8'], isFinished: true).setsDone, 1);
    });
  });

  group('a whole workout', () {
    WorkoutView workout(List<ExerciseView> exercises) =>
        WorkoutView(workout: _workout(_today), exercises: exercises);
    ExerciseView part(String id, List<String> today, {int? sets = 2}) => _view(
      today,
      id: id,
      plan: sets == null ? null : _effort('80x8'),
      sets: sets ?? 1,
    );

    test('sets, more and fewer than planned', () {
      final view = workout([
        part('a', ['40x10', '80x8', '80x8', '80x8']),
        part('b', ['80x8']),
        part('c', []),
        part('d', ['80x8'], sets: null),
      ]);
      expect(view.setsDone, 5);
      expect(view.setsPlanned, 3 + 2 + 2 + 1);
    });

    test('next exercise: the rest of the plan, then what was skipped', () {
      final done = ['80x8', '80x8'];
      final view = workout([
        part('a', []),
        part('b', done),
        part('c', done),
        part('d', ['80x8']),
        part('e', [], sets: null),
      ]);
      String? after(int index) =>
          view.after(view.exercises[index])?.exercise.id;
      expect([for (var i = 0; i < 5; i++) after(i)], ['d', 'd', 'd', 'e', 'a']);
      expect(workout([part('a', [])]).after(part('a', [])), isNull);
    });

    test('minutes never go below zero', () {
      final view = workout([]);
      expect(view.minutes(_today.add(const Duration(seconds: 119))), 1);
      expect(view.minutes(_today.subtract(const Duration(hours: 1))), 0);
    });
  });

  group('times', () {
    final rest = RunningRest(
      workoutId: 'w',
      setId: 's',
      started: _today,
      ends: _today.add(const Duration(minutes: 2)),
    );
    DateTime after(int seconds) => _today.add(Duration(seconds: seconds));

    test('the rest is a point in time', () {
      expect(rest.left(_today), const Duration(minutes: 2));
      expect(rest.left(after(36)), const Duration(seconds: 84));
      expect(rest.isOver(after(119)), isFalse);
      expect(rest.isOver(after(120)), isTrue);
      expect(rest.isOver(after(9999)), isTrue);
      expect(rest.left(after(-2)), const Duration(minutes: 2));
      expect(rest.isOver(after(-3600)), isTrue, reason: 'clock turned back');
      // The same moment in another time zone.
      expect(rest.left(after(36).toLocal()), const Duration(seconds: 84));
    });

    test('30 seconds more and less', () {
      const step = Duration(seconds: 30);
      expect(rest.changed(step, after(60)).ends, after(150));
      expect(rest.changed(-step, after(60)).ends, after(90));
      expect(rest.changed(-step, after(100)).isOver(after(100)), isTrue);
      expect(rest.changed(step, after(500)).ends, after(530));
      final back = rest.changed(step, after(-3600));
      expect(back.left(after(-3600)), step);
    });

    test('the end of a workout', () {
      Moment end(int lastSet, int now) => endOfWorkout(
        started: _at(_today),
        lastSet: _at(after(lastSet)),
        now: _at(after(now)),
      );
      expect(end(600, 900).utc, after(900));
      expect(end(600, 600 + 3600).utc, after(600 + 3600));
      expect(end(600, 600 + 3601).utc, after(600), reason: 'left behind');
      expect(end(600, 300).utc, after(600), reason: 'clock turned back');
      expect(end(-900, -600).utc, _today);
    });
  });
}
