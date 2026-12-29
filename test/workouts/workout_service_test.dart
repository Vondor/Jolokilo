// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_queries.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';
import 'package:jolokilo/domain/workout/times.dart';
import 'package:jolokilo/domain/workout/warmups.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';

import '../data/support.dart';
import 'support.dart';

void main() {
  late Directory folder;
  late JolokiloDatabase database;
  late Clock clock;
  late WorkoutService service;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
    await addPlans(database);
    clock = Clock(berlin('2026-12-24T17:00:00'));
    service = WorkoutService(database, now: clock.call);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<void> killAndOpen() async {
    await database.close();
    database = await openerFor(folder).open();
    service = WorkoutService(database, now: clock.call);
  }

  Future<WorkoutView> now() async => (await service.running())!;

  /// Every column of a workout and of all that belongs to it.
  Future<String> all(String workoutId) async {
    final text = StringBuffer();
    for (final (table, where) in [
      ('workout', 'id = ?'),
      ('workout_exercise', 'workout_id = ?'),
      for (final table in ['workout_exercise_muscle', 'logged_set'])
        (
          table,
          'workout_exercise_id IN '
              '(SELECT id FROM workout_exercise WHERE workout_id = ?)',
        ),
    ]) {
      for (final row in await database.read.sql(
        'SELECT * FROM $table WHERE $where ORDER BY rowid',
        [workoutId],
      )) {
        text.writeln('$table ${row.columns}');
      }
    }
    return '$text';
  }

  /// A finished workout with these bench press sets.
  Future<String> train(String plan, List<Effort> sets) async {
    final view = await service.begin(plan);
    for (final set in sets) {
      clock.forward(minutes: 3);
      await service.next(0, set);
    }
    clock.forward(minutes: 1);
    expect(await service.finish(view.workout.id), FinishOutcome.saved);
    return view.workout.id;
  }

  List<int> kilosOf(Iterable<LoggedSet> sets) => [
    for (final it in sets) it.done.weightGrams! ~/ 1000,
  ];

  group('starting', () {
    test('copies plan, folder, exercises, muscles and targets', () async {
      final view = await service.begin('push');
      expect(view.workout.planId, 'push');
      expect(view.workout.planName, 'Push');
      expect(view.workout.folderName, 'Split');
      expect(view.workout.started, clock.now);
      expect(
        [for (final it in view.exercises) it.exercise.exerciseName],
        ['Name of bench_press', 'Name of dips', 'Name of plank'],
      );
      final bench = view.exercises.first;
      expect(
        [for (final it in bench.muscles) (it.muscle, it.role)],
        [
          (TrainedMuscle.chest, MuscleRole.main),
          (TrainedMuscle.triceps, MuscleRole.helping),
        ],
      );
      final planned = bench.exercise.planned!;
      expect(planned.sets, 3);
      expect(planned.target.weightGrams, 80000);
      expect(planned.target.reps, 8);
      expect(planned.restSeconds, 120);
      expect(planned.numbersChanged, utc('2026-10-01T12:00:00'));
      expect(view.open, same(bench));
      expect(view.setsPlanned, 7);
    });

    test('nothing that happens to the plan changes the workout', () async {
      final done = await train('push', [kilos(80, 8), kilos(80, 7)]);
      final running = await service.begin('push');
      await service.addExercise(running.workout.id, 'own', nameOf: nameOf);
      await service.next(3, kilos(20, 10));
      final before = [await all(done), await all(running.workout.id)];

      await database.write((it) async {
        final bin = Deletion(utc('2026-12-24T18:00:00'));
        await it.change(Folders.table, 'folder', [
          Folders.name('Other'),
          Folders.isCurrent(false),
          Folders.deletion(bin),
        ]);
        await it.change(Plans.table, 'push', [
          Plans.name('Other'),
          Plans.archived(utc('2026-12-24T18:00:00')),
          Plans.deletion(bin),
        ]);
        await it.change(PlanExercises.table, 'push bench_press', [
          PlanExercises.sets(9),
          PlanExercises.target(kilos(200, 1)),
          PlanExercises.restSeconds(1),
          PlanExercises.position(7),
          PlanExercises.numbersChanged(utc('2026-12-24T18:00:00')),
        ]);
        await it.erase(PlanExercises.table, 'push dips');
        await it.change(Exercises.table, 'own', [
          Exercises.ownName('Other'),
          Exercises.deletion(bin),
        ]);
        await it.run("UPDATE exercise_muscle SET role = 'light'");
        await it.run("DELETE FROM exercise_muscle WHERE muscle = 'triceps'");
      });
      expect([await all(done), await all(running.workout.id)], before);

      // Erased for good after four weeks: only the links back get empty.
      await database.write((it) async {
        await it.erase(Plans.table, 'push');
        await it.erase(Folders.table, 'folder');
        await it.erase(Exercises.table, 'own');
      });
      expect(
        [await all(done), await all(running.workout.id)],
        [
          for (final text in before)
            text
                .replaceAll('plan_id: push', 'plan_id: null')
                .replaceAll('folder_id: folder', 'folder_id: null')
                .replaceAll('exercise_id: own', 'exercise_id: null'),
        ],
      );
      await service.next(3, kilos(20, 10));
      expect((await now()).exercises[3].setsDone, 2);
    });

    test('never starts a second one, also not from two sides', () async {
      final view = await service.begin('push');
      await service.next(0, kilos(80, 8));
      final again = await service.start('chest', nameOf: nameOf);
      expect((again as AlreadyRunning).workoutId, view.workout.id);
      final beside = await WorkoutService.beside(
        openerFor(folder),
        (it) => it.start('push', nameOf: nameOf),
      );
      expect(beside, isA<AlreadyRunning>());
      expect(await database.read.all(Workouts.table), hasLength(1));
    });

    test('drops one without a set, and has the plan and day of now', () async {
      final old = await service.begin('push');
      // One that was taken back is no set, either.
      final set = await service.next(0, kilos(80, 8));
      await service.removeSet(set.id);
      await service.addExercise(old.workout.id, 'own', nameOf: nameOf);
      await database.write(
        (it) => it.change(PlanExercises.table, 'push bench_press', [
          PlanExercises.target(kilos(85, 5)),
          PlanExercises.numbersChanged(clock.now.utc),
        ]),
      );
      clock.forward(days: 3);
      final view = await service.begin('push');
      expect(view.workout.id, isNot(old.workout.id));
      expect(view.workout.started, clock.now);
      expect(view.exercises, hasLength(3));
      expect(view.open!.exercise.planned!.target.reps, 5);
      expect(view.rest, isNull);
      expect(await service.past(), isEmpty);
      // The set that was taken back is still in the bin.
      expect(
        (await service.workout(old.workout.id))!.workout.deletion,
        isNotNull,
      );
    });

    test('finishes the old one first if the user says so', () async {
      final old = await service.begin('push');
      final last = await service.next(0, kilos(80, 8));
      final before = await all(old.workout.id);
      clock.forward(days: 3);
      expect(
        await service.start('push', nameOf: nameOf),
        isA<AlreadyRunning>(),
      );
      expect(await all(old.workout.id), before);
      expect(
        await service.start('no plan', nameOf: nameOf, finishRunning: true),
        isA<NothingToStart>(),
      );
      expect((await now()).workout.id, old.workout.id);

      await service.start('push', nameOf: nameOf, finishRunning: true);
      final finished = (await service.workout(old.workout.id))!;
      expect(finished.workout.ended, last.logged);
      expect(finished.setsDone, 1);
      expect((await now()).workout.started, clock.now);
      expect((await now()).isEmpty, isTrue);
    });

    test('knows a workout that was left behind', () async {
      await service.begin('push');
      clock.forward(hours: 7);
      await service.next(0, kilos(80, 8));
      // Past midnight, but the user is still training.
      clock.forward(minutes: 50);
      expect((await now()).workout.started.day, isNot(clock.now.day));
      expect((await now()).isLeftBehind(clock.now), isFalse);
      clock.forward(minutes: 20);
      expect((await now()).isLeftBehind(clock.now), isTrue);
    });

    test('not without exercises and not from the bin', () async {
      await database.write((it) async {
        await it.erase(PlanExercises.table, 'chest bench_press');
        await it.change(Plans.table, 'push', [
          Plans.deletion(Deletion(clock.now.utc)),
        ]);
      });
      for (final plan in ['chest', 'push', 'no plan']) {
        expect(
          await service.start(plan, nameOf: nameOf),
          isA<NothingToStart>(),
        );
      }
      expect(await service.running(), isNull);
    });
  });

  test('every set is there after the app was killed', () async {
    final started = clock.now;
    await service.begin('push');
    clock.forward(minutes: 5);
    await service.next(0, kilos(82.5, 6));
    final dips = (await now()).exercises[1].exercise.id;
    await service.openExercise(dips);
    clock.forward(seconds: 30);
    await killAndOpen();

    final view = await now();
    expect(view.workout.started, started);
    expect(view.open!.exercise.id, dips);
    final set = view.exercises.first.sets.single;
    expect(set.set.done.weightGrams, 82500);
    expect(set.set.logged.utc, utc('2026-12-24T17:05:00'));
    expect(view.exercises.first.next.numbers.weightGrams, 82500);
    expect(view.rest!.left(clock.now.utc), const Duration(seconds: 90));
  });

  group('sets', () {
    test('the same place is stored once, whoever comes first', () async {
      final bench = (await service.begin('push')).exercises.first;
      Future<LogOutcome> log(WorkoutService by, LoggedFrom from) => by.log(
        bench.exercise.id,
        place: bench.next.place,
        entry: SetEntry(kilos(80, from == LoggedFrom.app ? 8 : 9)),
        from: from,
      );
      final first = await WorkoutService.beside(
        openerFor(folder),
        (it) => log(it, LoggedFrom.notification),
        now: clock.call,
      );
      clock.forward(minutes: 1);
      final rest = (await now()).rest!;
      final second = await log(service, LoggedFrom.app);
      final stored = (first as SetStored).set;
      expect((second as SetWasThere).stored.id, stored.id);
      final view = await now();
      final only = view.exercises.first.sets.single.set;
      expect(only.done.reps, 9);
      expect(only.from, LoggedFrom.notification);
      // The rest was not started again.
      expect(view.rest!.ends, rest.ends);
    });

    test('two taps at the same moment store one set', () async {
      final bench = (await service.begin('push')).exercises.first;
      final outcomes = await Future.wait([
        for (var i = 0; i < 5; i++)
          service.log(
            bench.exercise.id,
            place: 1,
            entry: SetEntry(kilos(80, 8)),
          ),
      ]);
      expect(outcomes.whereType<SetStored>(), hasLength(1));
      expect((await now()).setsDone, 1);
    });

    test('more, fewer, another order, one added, one skipped', () async {
      await service.begin('push');
      for (var i = 0; i < 5; i++) {
        await service.next(0, kilos(80, 8));
      }
      await service.next(2, const Effort(seconds: 41));
      final id = (await now()).workout.id;
      final added = await service.addExercise(id, 'own', nameOf: nameOf);
      final view = await now();
      final own = view.exercises.last;
      expect(own.exercise.id, added);
      expect(view.open, same(own));
      expect(own.exercise.exerciseName, 'Curl on the red machine');
      expect(own.exercise.planned, isNull);
      expect(own.muscles, hasLength(2));
      expect(own.next.isReady, isFalse);
      await service.next(3, kilos(20, 12));
      expect(
        (await now()).rest!.length,
        const Duration(seconds: restWithoutPlanSeconds),
      );
      expect(await service.finish(id), FinishOutcome.saved);
      final done = (await service.workout(id))!;
      expect([for (final it in done.exercises) it.setsDone], [5, 0, 1, 1]);
      expect(done.setsDone, 7);
    });

    test('a heavier set turns those before into warm-ups', () async {
      await service.begin('push');
      final light = await service.next(0, kilos(40, 10));
      expect(light.isWarmup, isFalse);
      final heavy = await service.next(0, kilos(80, 8));
      var bench = (await now()).exercises.first;
      expect([for (final it in bench.sets) it.number], [null, 1]);
      expect(bench.next.number, 2);
      expect(bench.next.place, 3);
      // The user says: it was a real one. That stays, whatever comes.
      await service.change(light.id, SetEntry(light.done, warmupByUser: false));
      await service.next(0, kilos(82.5, 8));
      bench = (await now()).exercises.first;
      expect([for (final it in bench.sets) it.number], [1, 2, 3]);
      await service.change(light.id, SetEntry.of(light));
      expect((await now()).exercises.first.setsDone, 2);
      // Without the heavy ones it counts again.
      await service.removeSet(heavy.id);
      await service.removeSet(bench.sets.last.set.id);
      expect((await now()).exercises.first.setsDone, 1);
      await service.restoreSet(heavy.id);
      expect((await now()).exercises.first.sets.first.isWarmup, isTrue);
    });

    test('correct and take back, during and after the workout', () async {
      final view = await service.begin('push');
      final set = await service.next(0, kilos(80, 8), warmup: null);
      Future<void> correctAndUndo() async {
        final before = await all(view.workout.id);
        clock.forward(minutes: 10);
        final old = await service.change(
          set.id,
          SetEntry(kilos(82.5, 7), warmupByUser: true, note: ' Elbow \n'),
        );
        final changed = (await database.read.one(LoggedSets.table, set.id))!;
        expect(changed.done.weightGrams, 82500);
        expect(changed.note, 'Elbow');
        expect(changed.countsAsWarmup, isTrue);
        expect(changed.logged, set.logged);
        await service.change(old!.id, SetEntry.of(old));
        expect(await all(view.workout.id), before);
      }

      await correctAndUndo();
      await service.finish(view.workout.id);
      await correctAndUndo();
    });

    test('remove and take back, during and after the workout', () async {
      final view = await service.begin('push');
      final sets = [
        for (final weight in [40, 80, 85])
          await service.next(0, kilos(weight, 8)),
      ];
      Future<void> removeAndUndo() async {
        for (final set in sets) {
          final before = await all(view.workout.id);
          expect(await service.removeSet(set.id), isTrue);
          expect(await service.removeSet(set.id), isTrue, reason: 'twice');
          expect(await service.change(set.id, SetEntry.of(set)), isNull);
          final left = (await service.workout(view.workout.id))!;
          expect(left.exercises.first.sets, hasLength(2));
          await killAndOpen();
          expect(await service.restoreSet(set.id), isTrue);
          expect(await service.restoreSet(set.id), isTrue, reason: 'twice');
          expect(await all(view.workout.id), before);
        }
      }

      await removeAndUndo();
      await service.finish(view.workout.id);
      await removeAndUndo();
    });

    test('a removed set comes back beside the ones logged since', () async {
      await service.begin('push');
      final first = await service.next(0, kilos(80, 8));
      final second = await service.next(0, kilos(81, 8));
      await service.removeSet(second.id);
      expect((await now()).rest!.setId, first.id);
      final third = await service.next(0, kilos(82, 8));
      await service.removeSet(first.id);
      await service.restoreSet(second.id);
      await service.restoreSet(first.id);
      final view = await now();
      expect(
        [for (final it in view.exercises.first.sets) it.set.id],
        [first.id, second.id, third.id],
      );
      expect(view.rest!.setId, third.id);
      // An old notification that still offers the place of a removed set.
      await service.removeSet(third.id);
      final late = await service.log(
        view.exercises.first.exercise.id,
        place: third.position,
        entry: SetEntry(kilos(80, 8)),
      );
      expect((late as SetWasThere).stored.deletion, isNotNull);
    });

    test('comes back at the end if another part took its place', () async {
      final view = await service.begin('push');
      final set = await service.next(0, kilos(80, 8));
      await service.removeSet(set.id);
      await database.write(
        (it) => it.add(
          LoggedSets.table,
          LoggedSet(
            id: 'other',
            workoutExerciseId: view.exercises.first.exercise.id,
            position: set.position,
            done: kilos(90, 5),
            logged: clock.now,
          ),
        ),
      );
      expect(await service.restoreSet(set.id), isTrue);
      expect(
        [for (final it in (await now()).exercises.first.sets) it.set.id],
        ['other', set.id],
      );
    });

    test('numbers that are not whole are refused, nothing is lost', () async {
      final bench = (await service.begin('push')).exercises.first;
      await service.next(0, kilos(80, 8));
      final before = await all(bench.exercise.workoutId);
      for (final wrong in const [
        Effort(),
        Effort(weightGrams: 80000),
        Effort(weightGrams: 80000, reps: 0),
        Effort(seconds: 40),
      ]) {
        await expectLater(
          service.log(bench.exercise.id, place: 2, entry: SetEntry(wrong)),
          throwsArgumentError,
        );
      }
      expect(await all(bench.exercise.workoutId), before);
    });
  });

  group('last time', () {
    test('is that of the same plan, also if another one is newer', () async {
      final heavy = await train('push', [kilos(100, 5)]);
      clock.forward(days: 2);
      final light = await train('chest', [kilos(50, 15)]);
      clock.forward(days: 2);
      for (final (plan, then, numbers) in [
        ('push', heavy, kilos(100, 5)),
        ('chest', light, kilos(50, 15)),
      ]) {
        final bench = (await service.begin(plan)).exercises.first;
        expect(bench.lastTime!.workout.id, then);
        expect(bench.next.numbers.isSameAs(numbers), isTrue);
        final set = await service.next(0, numbers);
        expect(set.countsAsWarmup, isFalse);
        expect((await now()).betterThanLastTime, 0);
        await service.finish((await now()).workout.id);
        clock.forward(days: 1);
      }
    });

    test('is none the first time in a plan: the plan says it', () async {
      await train('push', [for (var i = 0; i < 3; i++) kilos(100, 5)]);
      clock.forward(days: 2);
      final view = await service.begin('chest');
      final bench = view.exercises.single;
      expect((bench.lastTime, bench.isFirstInPlan), (null, true));
      expect(bench.next.numbers.isSameAs(kilos(60, 15)), isTrue);
      final set = await service.next(0, kilos(60, 15));
      expect(set.countsAsWarmup, isFalse);
      await service.next(0, kilos(60, 14));
      await service.finish(view.workout.id);
      expect((await service.workout(view.workout.id))!.betterThanLastTime, 0);
      clock.forward(days: 2);
      final again = (await service.begin('chest')).exercises.single;
      expect(again.lastTime!.workout.id, view.workout.id);
      expect(again.isFirstInPlan, isFalse);
    });

    test('elsewhere fills in what the plan does not say', () async {
      await train('chest', [kilos(62.5, 15)]);
      await database.write(
        (it) => it.change(PlanExercises.table, 'push bench_press', [
          PlanExercises.target(const Effort(reps: 8)),
        ]),
      );
      clock.forward(days: 2);
      final view = await service.begin('push');
      expect(
        view.exercises.first.next.numbers.isSameAs(kilos(62.5, 8)),
        isTrue,
      );
      expect(view.exercises[1].isFirstInPlan, isFalse);
    });

    test('a weight carried into a plan never done is offered there', () async {
      await train('push', [kilos(80, 8)]);
      clock.forward(days: 1);
      await database.write(
        (it) => it.change(PlanExercises.table, 'chest bench_press', [
          PlanExercises.target(kilos(85, 15)),
          PlanExercises.numbersChanged(clock.now.utc),
        ]),
      );
      clock.forward(days: 1);
      final next = (await service.begin('chest')).exercises.single.next;
      expect(next.numbers.isSameAs(kilos(85, 15)), isTrue);
    });

    test('the plan changed between two sets is offered next time', () async {
      await service.begin('push');
      await service.next(0, kilos(80, 8));
      clock.forward(minutes: 1);
      await database.write(
        (it) => it.change(PlanExercises.table, 'push bench_press', [
          PlanExercises.target(kilos(120, 3)),
          PlanExercises.numbersChanged(clock.now.utc),
        ]),
      );
      clock.forward(minutes: 1);
      await service.next(0, kilos(80, 8));
      await service.finish((await now()).workout.id);
      clock.forward(days: 2);
      var next = (await service.begin('push')).exercises.first.next;
      expect(next.numbers.isSameAs(kilos(120, 3)), isTrue);
      // Only once: then what was done counts again.
      await service.next(0, kilos(110, 4));
      await service.finish((await now()).workout.id);
      clock.forward(days: 2);
      next = (await service.begin('push')).exercises.first.next;
      expect(next.numbers.isSameAs(kilos(110, 4)), isTrue);
    });

    test(
      'a light plan is not better than the warm-ups of a heavy one',
      () async {
        final heavy = [
          kilos(40, 10),
          kilos(60, 5),
          for (var i = 0; i < 3; i++) kilos(100, 5),
        ];
        final light = [for (var i = 0; i < 4; i++) kilos(60, 15)];
        for (var week = 0; week < 2; week++) {
          for (final (plan, sets) in [('push', heavy), ('chest', light)]) {
            final view = (await service.workout(await train(plan, sets)))!;
            expect(view.exercises.first.setsDone, plan == 'push' ? 3 : 4);
            expect(view.betterThanLastTime, 0, reason: '$plan, week $week');
            clock.forward(days: 3);
          }
        }
      },
    );

    test('skips workouts in the bin, without a set, only warm-ups', () async {
      final good = await train('push', [kilos(80, 8)]);
      clock.forward(days: 1);
      final binned = await train('push', [kilos(100, 8)]);
      await service.remove(binned);
      clock.forward(days: 1);
      // Only dips.
      final other = await service.begin('push');
      await service.next(1, const Effort(reps: 9));
      await service.finish(other.workout.id);
      clock.forward(days: 1);
      final warm = await service.begin('push');
      await service.next(0, kilos(20, 5), warmup: true);
      final removed = await service.next(0, kilos(120, 5));
      await service.removeSet(removed.id);
      await service.finish(warm.workout.id);
      clock.forward(days: 1);

      final view = await service.begin('push');
      expect(view.exercises.first.lastTime!.workout.id, good);
      expect(view.exercises[1].lastTime!.workout.id, other.workout.id);
      await service.restore(binned);
      expect((await now()).exercises.first.lastTime!.workout.id, binned);
    });

    test('of an old workout is the one before it, not a later one', () async {
      final ids = <String>[];
      for (final weight in [80, 85, 90]) {
        ids.add(await train('push', [kilos(weight, 8)]));
        clock.forward(days: 1);
      }
      Future<List<int>?> before(String id) async {
        final view = await service.workout(id);
        final lastTime = view!.exercises.first.lastTime;
        return lastTime == null ? null : kilosOf(lastTime.sets);
      }

      expect(await before(ids[0]), isNull);
      expect(await before(ids[1]), [80]);
      expect(await before(ids[2]), [85]);
      expect((await service.workout(ids[2]))!.betterThanLastTime, 1);
    });

    test(
      'the same exercise twice: first with first, second with second',
      () async {
        Future<WorkoutView> twice(List<num> weights) async {
          final view = await service.begin('chest');
          await service.addExercise(
            view.workout.id,
            'bench_press',
            nameOf: nameOf,
          );
          for (final (index, weight) in weights.indexed) {
            await service.next(index, kilos(weight, 8));
          }
          return now();
        }

        final first = await twice([100, 60]);
        await service.finish(first.workout.id);
        clock.forward(days: 1);
        var view = await twice([]);
        expect(
          [for (final it in view.exercises) kilosOf(it.lastTime!.sets)],
          [
            [100],
            [60],
          ],
        );
        await service.next(0, kilos(100, 8));
        await service.finish(view.workout.id);
        clock.forward(days: 1);
        // Then only the first one was done.
        view = await twice([]);
        expect(kilosOf(view.exercises.last.lastTime!.sets), [60]);
      },
    );

    test('the second one, never done, follows the plan', () async {
      await train('push', [kilos(80, 8)]);
      clock.forward(days: 1);
      await database.write((it) async {
        await it.add(
          PlanExercises.table,
          PlanExercise(
            id: 'light',
            planId: 'push',
            exerciseId: 'bench_press',
            position: 3,
            sets: 2,
            target: kilos(50, 20),
            restSeconds: 60,
            numbersChanged: utc('2026-10-01T12:00:00'),
          ),
        );
      });
      final view = await service.begin('push');
      expect(view.exercises.first.next.from, NumbersFrom.lastTime);
      expect(view.exercises.last.lastTime, isNull);
      expect(view.exercises.last.next.numbers.weightGrams, 50000);
      expect(view.exercises.last.next.from, NumbersFrom.plan);
    });

    test('rising sets every week: 60, 70, 80 and 3 of 3', () async {
      final rising = [kilos(60, 12), kilos(70, 10), kilos(80, 8)];
      await train('push', rising);
      for (var week = 0; week < 3; week++) {
        clock.forward(days: 7);
        await service.begin('push');
        for (final expected in rising) {
          final next = (await now()).exercises.first.next;
          expect(next.numbers.weightGrams, expected.weightGrams);
          await service.next(0, next.numbers);
        }
        final bench = (await now()).exercises.first;
        expect((bench.setsDone, bench.isDone), (3, true));
        final id = bench.exercise.workoutId;
        await service.finish(id);
        expect((await service.workout(id))!.betterThanLastTime, 0);
      }
    });

    test('is not a workout that was left while warming up', () async {
      final good = await train('push', [kilos(100, 5)]);
      clock.forward(days: 1);
      final left = await train('push', [kilos(20, 10), kilos(40, 8)]);
      clock.forward(days: 1);
      expect((await service.workout(left))!.setsDone, 0);
      final bench = (await service.begin('push')).exercises.first;
      expect(bench.lastTime!.workout.id, good);
      expect(bench.next.numbers.weightGrams, 100000);
    });

    test(
      'new repetitions in the plan keep a weight it does not have',
      () async {
        Future<void> plan(Effort target) => database.write(
          (it) => it.change(PlanExercises.table, 'push bench_press', [
            PlanExercises.target(target),
            PlanExercises.numbersChanged(clock.now.utc),
          ]),
        );
        await plan(const Effort(reps: 10));
        clock.forward(days: 1);
        await train('push', [kilos(60, 10), kilos(65, 8)]);
        clock.forward(days: 1);
        await plan(const Effort(reps: 5));
        clock.forward(days: 1);
        // Another plan in between changes nothing.
        await train('chest', [kilos(40, 15)]);
        clock.forward(days: 1);
        var next = (await service.begin('push')).exercises.first.next;
        expect(next.from, NumbersFrom.changedPlan);
        expect(next.numbers.isSameAs(kilos(60, 5)), isTrue);
        await service.next(0, next.numbers);
        next = (await now()).exercises.first.next;
        expect(next.numbers.isSameAs(kilos(65, 5)), isTrue);
      },
    );

    test('follows a weight changed in the plan since then', () async {
      await train('push', [kilos(82.5, 8)]);
      clock.forward(days: 1);
      await database.write(
        (it) => it.change(PlanExercises.table, 'push bench_press', [
          PlanExercises.target(kilos(85, 6)),
          PlanExercises.numbersChanged(clock.now.utc),
        ]),
      );
      clock.forward(days: 1);
      var next = (await service.begin('push')).exercises.first.next;
      expect(next.from, NumbersFrom.changedPlan);
      expect(next.numbers.weightGrams, 85000);
      // Changing the plan during the workout changes nothing in it.
      await database.write(
        (it) => it.change(PlanExercises.table, 'push bench_press', [
          PlanExercises.target(kilos(100, 6)),
          PlanExercises.numbersChanged(clock.now.utc),
        ]),
      );
      next = (await now()).exercises.first.next;
      expect(next.numbers.weightGrams, 85000);
    });
  });

  group('the rest', () {
    test('starts with the set, or by hand, or not at all', () async {
      final view = await service.begin('push');
      Future<RunningRest?> rest() async => (await now()).rest;
      final set = await service.next(0, kilos(80, 8));
      expect((await rest())!.setId, set.id);
      expect((await rest())!.ends, utc('2026-12-24T17:02:00'));
      // The switch is off: the new set ends the old rest all the same.
      await database.write((it) => it.setSetting(restStartsSetting, 'false'));
      final second = await service.log(
        view.exercises.first.exercise.id,
        place: 2,
        entry: SetEntry(kilos(80, 8)),
      );
      expect((second as SetStored).rest, isNull);
      expect(await rest(), isNull);
      clock.forward(seconds: 10);
      await service.startRest(second.set.id);
      expect((await rest())!.ends, utc('2026-12-24T17:02:10'));
      await service.endRest(view.workout.id);
      expect(await rest(), isNull);
      // The plan says: no rest after planks.
      await service.next(2, const Effort(seconds: 40));
      expect(await rest(), isNull);
    });

    test('runs on when a mistaken tap is taken back', () async {
      final view = await service.begin('push');
      Future<(String, DateTime)?> rest() async {
        final rest = (await now()).rest;
        return rest == null ? null : (rest.setId, rest.ends);
      }

      await service.next(0, kilos(80, 8));
      await service.changeRest(view.workout.id, const Duration(seconds: 30));
      final running = await rest();
      clock.forward(seconds: 20);
      final mistake = await service.next(1, const Effort(reps: 10));
      final itsOwn = await rest();
      expect(itsOwn, isNot(running));
      await killAndOpen();
      await service.removeSet(mistake.id);
      expect(await rest(), running);
      await service.removeSet(mistake.id);
      expect(await rest(), running, reason: 'twice');
      await service.restoreSet(mistake.id);
      expect(await rest(), itsOwn);
      await service.removeSet(mistake.id);
      expect(await rest(), running);

      // There was none: then there is none again.
      await service.endRest(view.workout.id);
      final other = await service.next(0, kilos(80, 8));
      await service.removeSet(other.id);
      expect(await rest(), isNull);
      await service.restoreSet(other.id);
      expect((await rest())!.$1, other.id);
      await service.finish(view.workout.id);
      expect(await database.read.setting('replaced_rest'), isNull);
    });

    test('30 seconds more from app and notification add up', () async {
      final view = await service.begin('push');
      await service.next(0, kilos(80, 8));
      const step = Duration(seconds: 30);
      await Future.wait([
        service.changeRest(view.workout.id, step),
        WorkoutService.beside(
          openerFor(folder),
          (it) => it.changeRest(view.workout.id, step),
          now: clock.call,
        ),
      ]);
      expect((await now()).rest!.ends, utc('2026-12-24T17:03:00'));
      clock.forward(minutes: 5);
      await service.changeRest(view.workout.id, step);
      expect((await now()).rest!.left(clock.now.utc), step);
      await service.finish(view.workout.id);
      expect(await service.changeRest(view.workout.id, step), isNull);
      expect(await database.read.all(RunningRests.table), isEmpty);
    });
  });

  group('finishing', () {
    test('early keeps the sets, and nothing can be added later', () async {
      final view = await service.begin('push');
      final id = view.workout.id;
      final set = await service.next(0, kilos(80, 8));
      clock.forward(minutes: 58);
      expect(await service.finish(id), FinishOutcome.saved);
      clock.forward(minutes: 5);
      expect(await service.finish(id), FinishOutcome.saved, reason: 'twice');
      expect(await service.running(), isNull);
      final done = (await service.workout(id))!;
      expect(done.minutes(clock.now.utc), 58);
      expect(done.open, isNull);
      expect(done.setsDone, 1);
      expect(await database.read.setting('open_workout_exercise'), isNull);

      final before = await contents(database);
      expect(
        await service.openExercise(view.exercises.last.exercise.id),
        isFalse,
      );
      expect(await service.openExercise('nothing'), isFalse);
      expect(
        await service.log(
          view.exercises.first.exercise.id,
          place: 2,
          entry: SetEntry(kilos(80, 8)),
          from: LoggedFrom.notification,
        ),
        isA<WorkoutIsOver>(),
      );
      expect(await service.addExercise(id, 'own', nameOf: nameOf), isNull);
      expect(await service.startRest(set.id), isNull);
      expect(await contents(database), before);
      expect(
        await service.start('chest', nameOf: nameOf),
        isA<WorkoutStarted>(),
      );
    });

    test('without a set leaves nothing behind', () async {
      final before = await contents(database);
      final view = await service.begin('push');
      final result = await service.finish(view.workout.id);
      expect(result, FinishOutcome.nothingToSave);
      expect(await contents(database), before);
      expect(
        await service.finish(view.workout.id),
        FinishOutcome.nothingToSave,
      );
    });

    test('with only removed sets goes to the bin with them', () async {
      final view = await service.begin('push');
      final set = await service.next(0, kilos(80, 8));
      await service.removeSet(set.id);
      expect(
        await service.finish(view.workout.id),
        FinishOutcome.nothingToSave,
      );
      expect(await service.running(), isNull);
      expect(await service.past(), isEmpty);
      await service.restore(view.workout.id);
      expect(await service.past(), isEmpty, reason: 'still without a set');
      await service.restoreSet(set.id);
      expect((await service.past()).single.sets, 1);
    });

    test('and comes back with the first set that comes back', () async {
      final view = await service.begin('push');
      final sets = [
        for (final reps in [8, 7]) await service.next(0, kilos(80, reps)),
      ];
      for (final set in sets) {
        await service.removeSet(set.id);
      }
      await service.finish(view.workout.id);
      await service.restoreSet(sets.last.id);
      expect((await service.past()).single.sets, 1);
      // The user's own removal of the workout stays.
      await service.remove(view.workout.id);
      await service.restoreSet(sets.first.id);
      expect(await service.past(), isEmpty);
    });

    test('counts better exercises, by hand: 1 of 3', () async {
      final first = await service.begin('push');
      for (final reps in [8, 8, 7]) {
        await service.next(0, kilos(80, reps));
      }
      await service.next(1, const Effort(reps: 10));
      await service.finish(first.workout.id);
      clock.forward(days: 3);
      final second = await service.begin('push');
      await service.next(0, kilos(40, 10));
      for (final reps in [8, 8, 6]) {
        await service.next(0, kilos(82.5, reps));
      }
      await service.next(1, const Effort(reps: 9));
      await service.next(2, const Effort(seconds: 60));
      clock.forward(minutes: 45);
      await service.finish(second.workout.id);
      final view = (await service.workout(second.workout.id))!;
      expect(view.betterThanLastTime, 1);
      expect(view.setsDone, 5);
      expect(view.minutes(clock.now.utc), 45);
      final shown = view.exercises.first.betterSet!;
      expect(shown.set.done.weightGrams, 82500);
      expect(shown.lastTime!.done.weightGrams, 80000);
    });

    test('past workouts, newest first, without those in the bin', () async {
      final ids = <String>[];
      for (var i = 0; i < 3; i++) {
        ids.add(await train('push', [kilos(40, 10), kilos(80, 8)]));
        clock.forward(days: 1);
      }
      await service.begin('push');
      await service.next(0, kilos(80, 8));
      expect(await service.remove((await now()).workout.id), isFalse);
      await service.remove(ids[1]);
      final past = await service.past();
      expect([for (final it in past) it.workout.id], [ids[2], ids[0]]);
      expect([for (final it in past) it.sets], [1, 1]);
      expect(await service.past(limit: 1), hasLength(1));
      final earlier = await service.past(
        before: past.first.workout.started.utc,
      );
      expect(earlier.single.workout.id, ids[0]);
    });
  });

  group('day and clock', () {
    test('over midnight it stays the day it started', () async {
      clock.now = berlin('2026-12-31T22:50:00');
      final view = await service.begin('push');
      expect(view.workout.started.day, '2026-12-31');
      clock.forward(minutes: 30);
      final set = await service.next(0, kilos(80, 8));
      expect(set.logged.day, '2027-01-01');
      expect((await now()).rest!.ends, utc('2026-12-31T23:22:00'));
      clock.forward(minutes: 10);
      await service.finish(view.workout.id);
      final past = (await service.past()).single.workout;
      expect(past.started.day, '2026-12-31');
      expect(past.ended!.day, '2027-01-01');
    });

    test('summer time ends: minutes and rest stay right', () async {
      // 02:40 summer time in Berlin; 20 minutes later it is 02:00 again.
      clock.now = Moment(utc('2026-10-25T00:40:00'), offsetMinutes: 120);
      final view = await service.begin('push');
      clock.now = Moment(utc('2026-10-25T00:59:00'), offsetMinutes: 120);
      await service.next(0, kilos(80, 8));
      clock.now = Moment(utc('2026-10-25T01:00:00'), offsetMinutes: 60);
      expect(
        (await now()).rest!.left(clock.now.utc),
        const Duration(minutes: 1),
      );
      final set = await service.next(0, kilos(80, 8));
      expect(set.position, 2);
      clock.now = Moment(utc('2026-10-25T01:10:00'), offsetMinutes: 60);
      await service.finish(view.workout.id);
      final done = (await service.workout(view.workout.id))!;
      expect(done.minutes(clock.now.utc), 30);
      expect(done.workout.started.day, '2026-10-25');
    });

    test('flying to another place keeps the day of the start', () async {
      clock.now = Moment(utc('2026-07-01T03:00:00'), offsetMinutes: -300);
      final view = await service.begin('push');
      clock.now = Moment(utc('2026-07-01T04:00:00'), offsetMinutes: 120);
      await service.next(0, kilos(80, 8));
      await service.finish(view.workout.id);
      final done = (await service.workout(view.workout.id))!.workout;
      expect(done.started.day, '2026-06-30');
      expect(done.started.offsetMinutes, -300);
      expect(done.ended!.day, '2026-07-01');
    });

    test('a clock turned back loses no set and no order', () async {
      final view = await service.begin('push');
      clock.forward(minutes: 10);
      final first = await service.next(0, kilos(80, 8));
      clock.forward(minutes: -120);
      final second = await service.next(0, kilos(80, 7));
      expect(
        [for (final it in (await now()).exercises.first.sets) it.set.id],
        [first.id, second.id],
      );
      expect((await now()).rest!.setId, second.id);
      await service.finish(view.workout.id);
      final done = (await service.workout(view.workout.id))!;
      expect(done.minutes(clock.now.utc), 10);
    });

    test('a workout left behind ends with its last set', () async {
      final view = await service.begin('push');
      clock.forward(minutes: 40);
      await service.next(0, kilos(80, 8));
      clock.forward(days: 1);
      await killAndOpen();
      // It is offered again, and can go on.
      expect((await now()).setsDone, 1);
      await service.finish(view.workout.id);
      final done = (await service.workout(view.workout.id))!;
      expect(done.minutes(clock.now.utc), 40);
    });
  });
}
