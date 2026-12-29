// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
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

List<LoggedSet> _sets(List<String> texts, DateTime start) {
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
    for (final (index, isWarmup) in computeWarmups(sets).indexed)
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
  bool isRunning = true,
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
            weightChanged: planChanged,
          ),
  );
  return ExerciseView(
    exercise,
    muscles: const [],
    allSets: _sets(today, _today),
    lastTime: lastTime.isEmpty
        ? null
        : LastTime(_workout(_before), exercise, _sets(lastTime, _before)),
    isRunning: isRunning,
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
          _view(today, lastTime: before, isRunning: false).isBetter;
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

    test('2: the plan, if its weight was changed after last time', () {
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
      // Changed between two sets: the later one is newer than the change.
      expectNext(
        _view(
          [],
          lastTime: ['80x8', '80x8'],
          plan: changed,
          planChanged: _before.add(const Duration(minutes: 1)),
        ),
        '80000 8',
        NumbersFrom.lastTime,
      );
      // The weight was taken out of the plan.
      expectNext(
        _view(
          [],
          lastTime: ['80x8'],
          plan: const Effort(reps: 5),
          planChanged: after,
        ),
        '80000 8',
        NumbersFrom.lastTime,
      );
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
      // A deload week, finished: the light sets were the real ones.
      final light = _view(['50x8'], lastTime: before, isRunning: false);
      expect(light.setsDone, 1);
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
