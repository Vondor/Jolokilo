// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/workout/own_goals.dart';
import 'package:jolokilo/domain/workout/warmups.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';

final _today = DateTime.utc(2026, 12, 29, 17);
final _before = DateTime.utc(2026, 12, 24, 17);

const _up = '40x12 50x10 60x8';
const _down = '60x8 50x10 40x12';

/// `80x8` is 80 kg and 8 repetitions, `x8` only the repetitions, `45s`
/// seconds. `w` behind it: the user called it a warm-up, `n`: called it none.
Effort _effort(String text) {
  if (text.endsWith('s')) {
    return Effort(seconds: int.parse(text.substring(0, text.length - 1)));
  }
  final [weight, reps] = text.replaceAll(RegExp('[wn]'), '').split('x');
  return Effort(
    weightGrams: weight.isEmpty ? null : (double.parse(weight) * 1000).round(),
    reps: int.parse(reps),
  );
}

List<String> _words(String text) => [
  ...text.split(' ').where((it) => it.isNotEmpty),
];

SetGoals _goals(String text) =>
    SetGoals.each([for (final it in _words(text)) _effort(it)]);

String _show(Effort? it) {
  if (it == null) return '-';
  if (it.seconds case final seconds?) return '${seconds}s';
  final weight = it.weightGrams == null ? '' : '${it.weightGrams! / 1000}';
  return '${weight.replaceAll('.0', '')}x${it.reps ?? ''}';
}

/// What the view says about [today] with the goals [plan], after a workout
/// with [lastTime]. Its goals were the same, or [planThen].
ExerciseView _view(
  String plan,
  String today, {
  String lastTime = '',
  String? planThen,
  bool isPlanChanged = false,
  bool isElsewhere = false,
  bool isFinished = false,
}) {
  final goals = _goals(plan);
  final first = goals.of(1);
  WorkoutExercise exercise(SetGoals goals) => WorkoutExercise(
    id: 'we',
    workoutId: 'w',
    exerciseId: 'bench_press',
    exerciseName: 'Bench press',
    kind: first.seconds != null
        ? ExerciseKind.seconds
        : plan.contains(RegExp(r'\dx'))
        ? ExerciseKind.weightAndReps
        : lastTime.isEmpty && today.isEmpty || '$lastTime$today'.contains('0x')
        ? ExerciseKind.weightAndReps
        : ExerciseKind.reps,
    position: 0,
    planned: PlannedCopy(
      sets: goals.sets,
      target: goals.target,
      restSeconds: 120,
      numbersChanged: isPlanChanged
          ? _before.add(const Duration(days: 1))
          : null,
    ),
  );
  List<LoggedSet> stored(
    String text,
    DateTime start,
    SetGoals goals,
    LastTime? before, {
    required bool isFinished,
  }) {
    LoggedSet set(int index, String text, {bool isWarmup = false}) => LoggedSet(
      id: '$start $index',
      workoutExerciseId: 'we',
      position: index + 1,
      done: _effort(text),
      warmupByUser: text.endsWith('w')
          ? true
          : text.endsWith('n')
          ? false
          : null,
      isWarmup: isWarmup,
      logged: Moment(start.add(Duration(minutes: index)), offsetMinutes: 60),
    );
    final sets = [
      for (final (index, it) in _words(text).indexed) set(index, it),
    ];
    return [
      for (final (index, isWarmup) in warmupsOf(
        sets,
        exercise: exercise(goals),
        goals: goals,
        lastTime: before,
        isFinished: isFinished,
      ).indexed)
        set(index, _words(text)[index], isWarmup: isWarmup),
    ];
  }

  final then = _goals(planThen ?? plan);
  final before = lastTime.isEmpty
      ? null
      : LastTime(
          Workout(
            id: 'then',
            planId: null,
            folderId: null,
            planName: 'Push',
            folderName: null,
            started: Moment(_before, offsetMinutes: 60),
          ),
          exercise(then),
          stored(lastTime, _before, then, null, isFinished: true),
          goals: then,
          isElsewhere: isElsewhere,
        );
  return ExerciseView(
    exercise(goals),
    muscles: const [],
    allSets: stored(today, _today, goals, before, isFinished: isFinished),
    lastTime: before,
    goals: goals,
  );
}

void main() {
  /// "60x8 lastTime".
  String next(ExerciseView view) =>
      '${_show(view.next.numbers)} ${view.next.from.name}';

  group('the numbers to offer', () {
    test('the first time each set has its own goal', () {
      for (final plan in [
        _up,
        _down,
        '80x12 80x10 80x8',
        '80x6 80x8 80x10',
        '40x12 50x10 60x8 50x10 40x12',
      ]) {
        final words = _words(plan);
        for (var done = 0; done < words.length; done++) {
          final view = _view(plan, words.take(done).join(' '));
          expect(next(view), '${words[done]} plan');
          expect(view.next.number, done + 1);
          expect(view.isSameAgain, words.take(done).contains(words[done]));
        }
      }
    });

    test('then the same set of last time, whatever the plan says', () {
      const before = '42.5x12 50x9 62.5x8';
      expect(next(_view(_up, '', lastTime: before)), '42.5x12 lastTime');
      expect(next(_view(_up, '42.5x12', lastTime: before)), '50x9 lastTime');
      final last = _view(_up, '42.5x12 50x9', lastTime: before);
      expect(next(last), '62.5x8 lastTime');
      expect(last.isSameAgain, isTrue);
    });

    test('a plan changed since then goes first, a gap in it stays filled', () {
      ExerciseView after(String plan, String today) =>
          _view(plan, today, lastTime: _up, planThen: _up, isPlanChanged: true);
      expect(next(after('45x12 55x10 65x8', '')), '45x12 changedPlan');
      expect(next(after('45x12 55x10 65x8', '45x12')), '55x10 changedPlan');
      expect(next(after('x10 x8 x6', '40x10')), '50x8 changedPlan');
    });

    test('from a workout with another plan come only gaps', () {
      ExerciseView view(String plan) =>
          _view(plan, '', lastTime: '55x10 65x8', isElsewhere: true);
      expect(next(view(_up)), '40x12 plan');
      expect(next(view('x12 x10 x8')), '55x12 plan');
      expect(view(_up).isSameAgain, isFalse);
    });

    test('a step of the pyramid is no other weight than usual', () {
      expect(next(_view(_up, _up)), '60x8 plan');
      expect(next(_view(_up, '40x12 50x10', lastTime: _up)), '60x8 lastTime');
      expect(
        next(_view(_down, '60x8 50x10', lastTime: _down)),
        '40x12 lastTime',
      );
    });

    test('who changes the weight changes it for the sets after it, too', () {
      expect(next(_view(_up, '42.5x12')), '52.5x10 today');
      expect(next(_view(_up, '42.5x12 52.5x10')), '62.5x8 today');
      expect(next(_view(_down, '55x8')), '45x10 today');
      // With the numbers of last time as with those of the plan.
      expect(
        next(_view(_up, '45x12', lastTime: '42.5x12 52.5x10 62.5x8')),
        '55x10 today',
      );
      // The newest change counts, and going back ends it.
      expect(next(_view(_up, '42.5x12 55x10')), '65x8 today');
      expect(next(_view(_up, '42.5x12 50x10')), '60x8 plan');
      expect(_view(_up, '42.5x12').isSameAgain, isFalse);
      // Repetitions alone change nothing.
      expect(next(_view(_up, '40x9')), '50x10 plan');
      // Small steps: 42.5 is the weight of the second set, but the
      // repetitions are those of the first.
      expect(next(_view('40x12 42.5x10 45x8', '42.5x12')), '45x10 today');
      expect(next(_view('10x12 20x8', '5x12 5x8 5x8')), '5x8 today');
    });

    test('another order is no other weight', () {
      expect(next(_view(_up, '50x10')), '50x10 plan');
      expect(next(_view(_up, '60x8')), '50x10 plan');
      expect(next(_view(_up, '60x5')), '50x10 plan');
      expect(next(_view(_down, '50x10')), '50x10 plan');
      // Never more than somebody has shown or planned.
      expect(next(_view(_up, '57.5x8')), '50x10 plan');
    });

    test('who does exactly the goals after more last time', () {
      const goals = '40x12 60x10 80x8 100x6';
      const before = '50x12 70x10 90x8 110x6';
      String after(String today) => next(_view(goals, today, lastTime: before));
      // With the first set left out: never more than was done last time.
      expect(after('60x10'), '70x10 lastTime');
      expect(after('60x10 80x8'), '90x8 lastTime');
      expect(after('60x10 80x8 100x6'), '110x6 lastTime');
      expect(after('110x6'), '70x10 lastTime');
      // From the first set on it is a lighter day.
      expect(after('40x12'), '60x10 today');
      expect(after('40x12 60x10 80x8'), '100x6 today');
      // More than both goes along, by what is more than both.
      expect(after('55x12'), '75x10 today');
      expect(
        next(_view('40x12 60x10', '40x12', lastTime: '30x12 60x10')),
        '60x10 lastTime',
      );
      expect(
        next(_view('40x12 60x10', '45x12', lastTime: '30x12 60x10')),
        '65x10 today',
      );
    });

    test('goals and sets of last time never lead to more than those', () {
      final random = Random(120);
      for (var round = 0; round < 20000; round++) {
        final count = 2 + random.nextInt(4);
        List<Effort> rising() {
          var weight = 20 + 2.5 * random.nextInt(20);
          return [
            for (var i = 0; i < count; i++)
              _effort(
                '${weight += 2.5 * (1 + random.nextInt(8))}'
                'x${1 + random.nextInt(15)}',
              ),
          ];
        }

        final goals = rising();
        final before = rising();
        final isPlanFirst = random.nextInt(4) == 0;
        final own = OwnGoals(
          SetGoals.each(goals),
          lastTime: before,
          isPlanFirst: isPlanFirst,
        );
        final today = <Effort>[];
        for (var place = 0; place < count; place++) {
          if (random.nextInt(3) == 0) continue;
          today.add(
            isPlanFirst || random.nextBool() ? goals[place] : before[place],
          );
          if (today.length == count) break;
          final offered = own.next(today).$1.weightGrams!;
          expect(
            offered,
            lessThanOrEqualTo(
              max(
                goals[today.length].weightGrams!,
                isPlanFirst ? 0 : before[today.length].weightGrams!,
              ),
            ),
            reason:
                'goals ${goals.map(_show)}, last ${before.map(_show)}, '
                'today ${today.map(_show)}',
          );
        }
      }
    });

    test('more sets than planned', () {
      expect(next(_view(_up, _up)), '60x8 plan');
      expect(next(_view(_up, _up, lastTime: _up)), '60x8 lastTime');
      expect(next(_view(_up, _up, lastTime: '$_up 40x15')), '40x15 lastTime');
      expect(
        next(_view(_up, '$_up 40x15', lastTime: '$_up 40x15')),
        '40x15 lastTime',
      );
    });

    test('last time ended early, or a set was left out', () {
      final early = _view(_up, '40x12 50x10', lastTime: '40x12 50x10');
      expect(next(early), '60x8 plan');
      expect(early.isSameAgain, isFalse);
      expect(_show(early.lastTimeAt(3)), '-');

      final leftOut = _view(_up, '', lastTime: '50x10 60x8');
      expect(next(leftOut), '40x12 plan');
      expect(
        [for (var i = 1; i < 5; i++) _show(leftOut.lastTimeAt(i))],
        ['-', '50x10', '60x8', '-'],
      );
    });

    test('a weight nobody knows is entered once', () {
      const plan = 'x12 x10 x8';
      final first = _view(plan, '');
      expect(next(first), 'x12 plan');
      expect(first.next.isReady, isFalse);
      expect(next(_view(plan, '40x12')), '40x10 today');
      expect(next(_view(plan, '40x12 50x10')), '50x8 today');
      expect(next(_view(plan, '', lastTime: _up)), '40x12 lastTime');
    });

    test('repetitions and seconds alone', () {
      const reps = 'x12 x10 x8';
      expect(next(_view(reps, 'x11')), 'x10 plan');
      expect(next(_view(reps, 'x12', lastTime: 'x13 x11 x8')), 'x11 lastTime');
      const seconds = '60s 45s 30s';
      expect(next(_view(seconds, '')), '60s plan');
      expect(next(_view(seconds, '60s 45s')), '30s plan');
      expect(_view(seconds, '20s 60s').sets.map((it) => it.number), [1, 2]);
    });
  });

  test('which set of the plan it was', () {
    List<int> places(String done, String plan) =>
        placesOf([for (final it in _words(done)) _effort(it)], _goals(plan));
    expect(places(_up, _up), [1, 2, 3]);
    expect(places('40x12 50x10', _up), [1, 2]);
    expect(places('50x10 60x8', _up), [2, 3]);
    expect(places('50x9 60x8', _up), [2, 3]);
    expect(places('40x12 60x8', _up), [1, 3]);
    expect(places('60x8', _up), [3]);
    // Stronger by exactly one step, and by something else.
    expect(places('50x12 60x10', _up), [1, 2]);
    expect(places('52.5x12 62.5x10', _up), [1, 2]);
    expect(places('80x10 80x8', '80x10 80x8 80x6'), [1, 2]);
    expect(places('x10 x8', 'x12 x10 x8'), [1, 2]);
    expect(places('$_up 60x8', _up), [1, 2, 3, 4]);
  });

  group('warm-ups', () {
    /// As the page shows them after every set: "w w 1 2". With "|" after the
    /// workout was finished.
    List<String> shown(String plan, String today, {String lastTime = ''}) {
      String numbers(ExerciseView view) =>
          view.sets.map((it) => it.number ?? 'w').join(' ');
      final words = _words(today);
      return [
        for (var count = 1; count <= words.length; count++)
          numbers(_view(plan, words.take(count).join(' '), lastTime: lastTime)),
        '| ${numbers(_view(plan, today, lastTime: lastTime, isFinished: true))}',
      ];
    }

    test('what is planned counts from the first set on', () {
      for (final plan in [_up, _down, '20x15 60x10 100x5', '60x8 20x20']) {
        final words = _words(plan);
        String all(int count) => List.generate(count, (it) => it + 1).join(' ');
        for (final lastTime in ['', plan]) {
          expect(shown(plan, plan, lastTime: lastTime), [
            for (var count = 1; count <= words.length; count++) all(count),
            '| ${all(words.length)}',
          ]);
        }
      }
      // Also when last time was much heavier.
      expect(shown(_up, '40x12', lastTime: '60x12 70x10 80x8'), ['1', '| 1']);
      // And with the one of last time, when that was lighter than the plan.
      expect(shown(_up, '30x12', lastTime: '30x12 40x10 50x8'), ['1', '| 1']);
    });

    test('lighter ones before that are still found', () {
      expect(shown(_up, '20x10 $_up'), [
        'w',
        'w 1',
        'w 1 2',
        'w 1 2 3',
        '| w 1 2 3',
      ]);
      expect(shown(_down, '20x10 40x5 60x8 50x10'), [
        'w',
        'w w',
        'w w 1',
        'w w 1 2',
        '| w w 1 2',
      ]);
      // Almost as heavy as the first one: the next set makes it clear.
      expect(shown(_up, '35x8 40x12 50x10'), ['1', 'w 1', 'w 1 2', '| w 1 2']);
      expect(shown(_up, '20x10 20x10 40x12'), ['w', 'w w', 'w w 1', '| w w 1']);
      // Also when everything is a bit heavier today.
      expect(shown(_up, '20x10 42.5x12 52.5x10').last, '| w 1 2');
    });

    test('few repetitions almost as heavy as the first one, too', () {
      for (final lastTime in ['', _up]) {
        final view = _view(_up, '35x3', lastTime: lastTime);
        expect(view.sets.single.number, isNull);
        expect(_show(view.next.numbers), '40x12');
        expect(view.next.number, 1);
      }
      expect(shown(_up, '20x10 30x5 35x3 40x12 50x10'), [
        'w',
        'w w',
        'w w w',
        'w w w 1',
        'w w w 1 2',
        '| w w w 1 2',
      ]);
      expect(shown(_up, '35x3 35x3 40x12'), ['w', 'w w', 'w w 1', '| w w 1']);
      // Also if the first planned set is done with more than planned.
      expect(shown(_up, '35x3 45x12'), ['w', 'w 1', '| w 1']);
      // Half of the repetitions is few, more isn't.
      expect(shown(_up, '37.5x6').first, 'w');
      expect(shown(_up, '37.5x7').first, '1');
      // As heavy as planned is a set, however few there were.
      expect(shown(_up, '40x3').first, '1');
      // Somebody who left out the first set is offered the third one.
      expect(shown(_up, '37.5x5 47.5x10'), ['w', '1 2', '| 1 2']);
      // The user's word, and a workout with nothing else.
      expect(shown(_up, '35x3n 40x12'), ['1', '1 2', '| 1 2']);
      expect(shown(_up, '35x3'), ['w', '| 1']);
      expect(shown(_up, '35x3 35x3 35x3').last, '| 1 2 3');
    });

    test('a planned set is none, also if it is light and comes first', () {
      expect(shown('60x20 50x5', '50x5').first, '1');
      expect(shown('60x20 50x5', '50x6').first, '1');
      expect(shown('60x20 50x5', '50x4').first, 'w');
      // Nor one that was done last time.
      expect(shown('60x20 70x15', '55x8', lastTime: '60x20 55x8').first, '1');

      final random = Random(80);
      var light = 0;
      for (var round = 0; round < 5000; round++) {
        final goals = [
          for (var i = 1 + random.nextInt(4); i >= 0; i--)
            '${20 + 2.5 * random.nextInt(33)}x${1 + random.nextInt(20)}',
        ];
        final plan = goals.join(' ');
        if (!_goals(plan).differ) continue;
        final today = goals[random.nextInt(goals.length)];
        final weight = _effort(today).weightGrams!;
        final first = _effort(goals.first).weightGrams!;
        if (weight < first * 0.8) continue;
        if (weight < first) light++;
        final view = _view(
          plan,
          today,
          lastTime: random.nextBool() ? plan : '',
        );
        expect(view.sets.single.number, 1, reason: '$today of $plan');
      }
      expect(light, greaterThan(100));
    });

    test('a bit lighter today is no warm-up', () {
      expect(shown(_up, '37.5x12 47.5x10 57.5x8'), [
        '1',
        '1 2',
        '1 2 3',
        '| 1 2 3',
      ]);
      expect(
        shown('40x12 42.5x10 45x8', '37.5x12 40x10 42.5x8').last,
        '| 1 2 3',
      );
    });

    test('a light day counts when it is over', () {
      expect(shown(_up, '25x12 30x10 35x8').last, '| 1 2 3');
      expect(shown(_up, '30x12 40x10 50x8').last, '| 1 2 3');
      expect(shown(_down, '40x8 40x10'), ['w', '1 2', '| 1 2']);
      expect(shown(_up, '10x10 15x5'), ['w', 'w w', '| w w']);
    });

    test('what the user says wins', () {
      expect(shown(_up, '20x10n'), ['1', '| 1']);
      expect(shown(_up, '40x12w 40x12 50x10'), [
        'w',
        'w 1',
        'w 1 2',
        '| w 1 2',
      ]);
      expect(shown(_up, '20x10 30x5n 40x12').last, '| w 1 2');
    });

    test('without any weight to compare with, all of them count', () {
      expect(shown('x12 x10 x8', '40x12 50x10 60x8').last, '| 1 2 3');
    });

    test('any planned pyramid, done as planned after some lighter sets', () {
      final random = Random(4);
      for (var round = 0; round < 5000; round++) {
        final goals = [
          for (var i = 1 + random.nextInt(5); i >= 0; i--)
            '${20 + 2.5 * random.nextInt(33)}x${1 + random.nextInt(20)}',
        ];
        final plan = goals.join(' ');
        if (!_goals(plan).differ) continue;
        final first = _effort(goals.first).weightGrams! / 1000;
        final warmups = [
          for (var i = random.nextInt(3); i > 0; i--)
            '${first * (0.7 - i / 5)}x5',
        ];
        final isFinished = random.nextBool();
        final view = _view(
          plan,
          [...warmups, ...goals].join(' '),
          lastTime: random.nextBool() ? plan : '',
          isFinished: isFinished,
        );
        expect(view.sets.map((it) => it.number), [
          for (final _ in warmups) null,
          for (var place = 1; place <= goals.length; place++) place,
        ], reason: '$plan after $warmups');
      }
    });
  });

  group('better than last time', () {
    /// "50x10<40x10", for each set of today.
    List<String> pairs(ExerciseView view) => [
      for (final it in view.sets)
        '${_show(it.set.done)}<${_show(it.lastTime?.done)}',
    ];

    test('the same set of the plan belongs together', () {
      final view = _view(
        '40x10 50x10 60x10',
        '50x10 60x10 70x10',
        lastTime: '40x10 50x10 60x10',
      );
      expect(pairs(view), ['50x10<40x10', '60x10<50x10', '70x10<60x10']);
      expect(view.isBetter, isTrue);
    });

    test('also with a warm-up more, and with a set left out', () {
      expect(pairs(_view(_up, '20x5 40x12 50x11 60x8', lastTime: _up)), [
        '20x5<-',
        '40x12<40x12',
        '50x11<50x10',
        '60x8<60x8',
      ]);
      expect(pairs(_view(_up, '50x10 62.5x8', lastTime: _up)), [
        '50x10<50x10',
        '62.5x8<60x8',
      ]);
      expect(pairs(_view(_up, '40x12 50x10 62.5x8', lastTime: '50x10 60x8')), [
        '40x12<-',
        '50x10<50x10',
        '62.5x8<60x8',
      ]);
    });

    test('after the plan was turned around: the closest weight', () {
      final view = _view(
        _down,
        '62.5x8 50x10 40x12',
        lastTime: _up,
        planThen: _up,
        isPlanChanged: true,
      );
      expect(pairs(view), ['62.5x8<60x8', '50x10<50x10', '40x12<40x12']);
      expect(view.isBetter, isTrue);
    });

    test('the same is never better, one raised set always is', () {
      final random = Random(59);
      String mark() => ['', '', '', 'w', 'n'][random.nextInt(5)];
      var raisedOnes = 0;
      for (var round = 0; round < 20000; round++) {
        String numbers() =>
            '${20 + 2.5 * random.nextInt(33)}x${1 + random.nextInt(20)}';
        final goals = [for (var i = random.nextInt(5); i >= 0; i--) numbers()];
        if (!_goals(goals.join(' ')).differ) continue;
        final done = [
          for (var i = 0; i <= random.nextInt(6); i++)
            random.nextInt(3) == 0 ? numbers() : goals[i % goals.length],
        ];
        String marked(List<String> sets) =>
            sets.map((it) => '$it${mark()}').join(' ');
        final before = marked(done);
        ExerciseView view(String today) => _view(
          goals.join(' '),
          today,
          lastTime: before,
          isFinished: random.nextBool(),
        );
        final same = view(marked(done));
        if (same.lastTime!.sets.isEmpty) continue;
        expect(same.isBetter, isFalse, reason: '$before, the same again');

        final index = random.nextInt(done.length);
        final old = _effort(done[index]);
        final raised = [...done];
        raised[index] = random.nextBool()
            ? '${old.weightGrams! / 1000 + 2.5 * (1 + random.nextInt(8))}x${old.reps}'
            : '${old.weightGrams! / 1000}x${old.reps! + 1 + random.nextInt(5)}';
        final better = view(marked(raised));
        final isWarmup =
            better.sets[index].isWarmup &&
            better.lastTime!.allSets[index].countsAsWarmup;
        expect(
          better.isBetter,
          !isWarmup,
          reason: '$raised after $before, goals $goals: ${pairs(better)}',
        );
        if (!isWarmup) raisedOnes++;
      }
      expect(raisedOnes, greaterThan(8000));
    });
  });
}
