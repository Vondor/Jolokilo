// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/progress/test_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/progress/questions.dart';
import 'package:jolokilo/domain/progress/test_result.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';

import '../../features/progress/samples.dart';
import '../../features/progress/try_samples.dart';
import '../../support/services.dart';

const _bench = 'bench_press';

void main() {
  late Directory folder;
  late AppServices services;
  late JolokiloDatabase database;
  var now = today;
  late TestStore store;

  setUp(() async {
    now = today;
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder, now: () => now);
    database = services.database;
    store = TestStore(database, now: () => now);
    await database.write(
      (it) => it.add(
        Folders.table,
        const Folder(id: 'split', name: 'Split', position: 0),
      ),
    );
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  void goTo(int daysLater) => now = daysBefore(-daysLater);

  Future<ExerciseToTry> read([String id = _bench]) async =>
      (await store.read(id, await services.exerciseList))!;
  Future<PlanExercise> row(String id) async =>
      (await database.read.one(PlanExercises.table, id))!;
  Future<List<ProgressTest>> tests() => database.read.all(ProgressTests.table);
  Future<Undo> start([int index = 0, String id = _bench]) async =>
      (await store.start(id, (await read(id)).suggestions[index]))!;
  Future<WorkoutQuestion?> question(String workout) async =>
      store.questionAfter(workout, await services.exerciseList);

  Future<void> fillFlat({bool plans = true}) => database.write((it) async {
    await train(it, _bench, flat);
    if (!plans) return;
    await addPlan(it, 'Push');
    await addPlan(it, 'Chest', sets: 3);
  });

  test('a test changes every plan, and "Undo" takes all back', () async {
    await fillFlat();
    final suggested = await read();
    expect(suggested.suggestions.map((it) => it.change), [
      ProgressChange.moreSets,
      ProgressChange.moreWeight,
      ProgressChange.fewerSets,
    ]);
    // Nothing changes by looking.
    expect((await row('Push $_bench')).sets, 4);
    final undo = await start();
    expect((await row('Push $_bench')).sets, 5);
    expect((await row('Chest $_bench')).sets, 4);
    final test = (await read()).test!;
    expect(test.records, hasLength(2));
    expect(test.endsDay, '2027-02-23');
    expect((await read()).suggestions, isEmpty);
    await undo();
    expect((await row('Push $_bench')).sets, 4);
    expect((await row('Chest $_bench')).sets, 3);
    expect(await tests(), isEmpty);
    expect((await read()).suggestions, hasLength(3));
  });

  test(
    'more weight counts from the next workout on, and so does going back',
    () async {
      await fillFlat();
      await start(1);
      var push = await row('Push $_bench');
      expect(push.target.weightGrams, 82500);
      expect(push.numbersChanged, now.utc);
      goTo(56);
      final it = await read();
      expect(it.back.changes, hasLength(2));
      final undo = await store.end(
        it.test!,
        goBack: true,
        outcome: TestOutcome.cannotTell,
      );
      push = await row('Push $_bench');
      expect(push.target.weightGrams, 80000);
      expect(push.numbersChanged, now.utc);
      expect((await tests()).map((it) => (it.result, it.decision)).toSet(), {
        ('cannot_tell', 'back'),
      });
      await undo();
      expect((await row('Push $_bench')).target.weightGrams, 82500);
      expect((await read()).test, isNotNull);
    },
  );

  group("a friend's plan in a test of more weight", () {
    const his = 'Strong $_bench';

    /// 80 kg in the user's own plan, [grams] in the friend's, the switch on.
    Future<void> fill({String trained = 'Push', int grams = 200000}) =>
        database.write((it) async {
          await addPlan(it, 'Push');
          await addPlan(
            it,
            'Strong',
            target: Effort(weightGrams: grams, reps: 8),
          );
          await it.change(PlanExercises.table, his, [
            PlanExercises.numbersChanged(PlanExercise.byFriend),
          ]);
          for (final id in ['Push $_bench', his]) {
            await it.change(PlanExercises.table, id, [
              PlanExercises.weightInAllPlans(true),
            ]);
          }
          await it.add(
            Plans.table,
            Plan(
              id: 'New',
              folderId: null,
              name: 'New',
              position: 9,
              created: today.utc,
            ),
          );
          await train(it, _bench, flat, plan: trained);
        });

    /// What a new place of the exercise gets; it is gone again afterwards.
    Future<int?> offered() async {
      final editor = PlanEditor(database, now: () => now);
      await editor.addExercise('New', _bench, id: 'next');
      final grams = (await row('next')).target.weightGrams;
      await editor.removeExercise('next');
      return grams;
    }

    /// What the next workout with his plan starts from.
    Future<int?> nextWorkout() async {
      final workouts = WorkoutService(database, now: () => now);
      final started = await workouts.start('Strong', nameOf: (it) => it.id);
      final id = (started as WorkoutStarted).workoutId;
      final view = await workouts.running();
      await database.write((it) => it.erase(Workouts.table, id));
      return view!.exercises.single.next.numbers.weightGrams;
    }

    /// Ten days after the start, as the test asked for.
    Future<void> trainHis(double kilos) => database.write(
      (it) =>
          train(it, _bench, [(-10, kilos, 8)], plan: 'Strong', prefix: 'his '),
    );
    Future<void> goBack() async {
      goTo(56);
      await store.end((await read()).test!, goBack: true);
    }

    test('that was never trained keeps its mark, and going back leaves '
        'nothing behind', () async {
      await fill();
      expect(await offered(), 80000);
      final undoStart = await start(1);
      expect((await row(his)).target.weightGrams, 202500);
      expect((await row(his)).hasFriendsWeight, isTrue);
      expect((await row('Push $_bench')).numbersChanged, now.utc);
      expect(await offered(), 82500);
      expect(await nextWorkout(), 202500);
      await undoStart();
      expect((await row(his)).hasFriendsWeight, isTrue);

      await start(1);
      goTo(56);
      final undoEnd = await store.end((await read()).test!, goBack: true);
      expect((await row(his)).target.weightGrams, 200000);
      expect((await row(his)).hasFriendsWeight, isTrue);
      expect(await offered(), 80000);
      expect(await nextWorkout(), 200000);
      await undoEnd();
      expect((await row(his)).target.weightGrams, 202500);
      expect((await row(his)).hasFriendsWeight, isTrue);
      expect(await offered(), 82500);
    });

    test('keeping the change does not make its weight his own', () async {
      await fill();
      await start(1);
      goTo(56);
      await store.end((await read()).test!, goBack: false);
      expect((await row(his)).hasFriendsWeight, isTrue);
      expect(await offered(), 82500);
    });

    test('that the user trains becomes his own, or the next workout would not '
        'start from its numbers', () async {
      await fill(trained: 'Strong', grams: 80000);
      final undo = await start(1);
      expect((await row(his)).target.weightGrams, 82500);
      expect((await row(his)).numbersChanged, now.utc);
      expect(await nextWorkout(), 82500);
      await undo();
      expect((await row(his)).hasFriendsWeight, isTrue);

      await start(1);
      await trainHis(82.5);
      await goBack();
      expect((await row(his)).target.weightGrams, 80000);
      expect(await nextWorkout(), 80000);
    });

    test('first trained during the test: going back counts in the next '
        'workout', () async {
      await fill();
      await start(1);
      await trainHis(202.5);
      expect((await row(his)).hasFriendsWeight, isTrue);
      await goBack();
      expect((await row(his)).target.weightGrams, 200000);
      expect(await nextWorkout(), 200000);
    });
  });

  test('going back gives the numbers of the plan, not what was done', () async {
    // The plan says 80 kg × 8, the last workout with it had 80 kg × 7.
    final sevenLast = [...flat.take(flat.length - 1), (1, 80.0, 7)];
    await database.write((it) async {
      await addPlan(it, 'Push');
      await train(it, _bench, sevenLast, plan: 'Push');
    });
    await start(1);
    var push = await row('Push $_bench');
    expect((push.target.weightGrams, push.target.reps), (82500, 8));
    final it = await read();
    expect(it.back.isExact, isTrue);
    await store.end(it.test!, goBack: true);
    push = await row('Push $_bench');
    expect((push.target.weightGrams, push.target.reps), (80000, 8));
  });

  test('more sets than planned: 3 in the plan, 4 done, 5, back to 3', () async {
    await database.write((it) async {
      await addPlan(it, 'Push', sets: 3);
      await train(it, _bench, flat, plan: 'Push');
    });
    await start();
    expect((await row('Push $_bench')).sets, 5);
    await store.end((await read()).test!, goBack: true);
    expect((await row('Push $_bench')).sets, 3);
  });

  test('another number changed by the user stays, and is not hidden', () async {
    await fillFlat();
    await start();
    await database.write(
      (it) => it.change(PlanExercises.table, 'Push $_bench', [
        PlanExercises.target(const Effort(weightGrams: 85000, reps: 8)),
      ]),
    );
    final it = await read();
    expect(it.back.changes, hasLength(2));
    expect(it.back.isExact, isFalse);
    await store.end(it.test!, goBack: true);
    final push = await row('Push $_bench');
    expect((push.sets, push.target.weightGrams), (4, 85000));
  });

  test('plans that went out of sight go back, too, and it is said', () async {
    await fillFlat();
    await start();
    final plans = PlanStore(database, now: () => now);
    await plans.archivePlan('Push');
    await plans.binPlan('Chest');
    final it = await read();
    expect(
      {
        for (final it in it.back.changes)
          it.planName: (it.isArchived, it.isInBin),
      },
      {'Push': (true, false), 'Chest': (false, true)},
    );
    expect(it.back.isExact, isTrue);
    await store.end(it.test!, goBack: true);
    expect((await row('Push $_bench')).sets, 4);
    expect((await row('Chest $_bench')).sets, 3);
  });

  test('a plan put away while the page was open is not changed', () async {
    await fillFlat();
    final seen = (await read()).suggestions.first;
    await PlanStore(database, now: () => now).archivePlan('Chest');
    expect(await store.start(_bench, seen), isNull);
    expect((await row('Push $_bench')).sets, 4);
  });

  test('keeping changes no plan', () async {
    await fillFlat();
    await start();
    goTo(56);
    await store.end((await read()).test!, goBack: false, outcome: .better);
    expect((await row('Push $_bench')).sets, 5);
    expect((await read()).test, isNull);
    expect((await tests()).map((it) => it.decision).toSet(), {'keep'});
  });

  test('without a plan nothing is changed, but the test runs', () async {
    await fillFlat(plans: false);
    final places = (await read()).suggestions.first.places;
    expect(places.single.place, isNull);
    final undo = await start();
    expect((await read()).test!.records.single.planExerciseId, isNull);
    expect((await read()).back.changes, isEmpty);
    await undo();
    expect(await tests(), isEmpty);
  });

  test('plans in the archive or in the bin are left alone', () async {
    await fillFlat();
    final plans = PlanStore(database, now: () => now);
    await plans.archivePlan('Push');
    await plans.binPlan('Chest');
    expect((await read()).suggestions.first.places.single.place, isNull);
  });

  test('a plan changed or deleted during the test', () async {
    await fillFlat();
    await start();
    final editor = PlanEditor(database, now: () => now);
    // The user has their own idea for one plan, the other loses the exercise.
    final push = await row('Push $_bench');
    await editor.changeExercise(
      PlanExercise(
        id: push.id,
        planId: push.planId,
        exerciseId: push.exerciseId,
        position: 0,
        sets: 2,
        target: push.target,
        restSeconds: push.restSeconds,
      ),
    );
    final undo = await editor.removeExercise('Chest $_bench');
    goTo(56);
    var back = (await read()).back;
    expect(back.changes, isEmpty);
    expect(back.changedByUser, ['Push']);
    // Back in the plan, it can be put back again.
    await undo();
    var it = await read();
    back = it.back;
    expect(back.changes.map((it) => it.planName), ['Chest']);
    expect(back.isExact, isFalse);
    await store.end(it.test!, goBack: true);
    expect((await row('Push $_bench')).sets, 2);
    expect((await row('Chest $_bench')).sets, 3);
    // A plan erased for good takes nothing with it.
    it = await read();
    expect(it.test, isNull);
  });

  test('the plan was changed while the page was open', () async {
    await fillFlat();
    final seen = (await read()).suggestions.first;
    await database.write(
      (it) => it.change(PlanExercises.table, 'Chest $_bench', [
        PlanExercises.sets(6),
      ]),
    );
    expect(await store.start(_bench, seen), isNull);
    expect((await row('Push $_bench')).sets, 4);
    expect(await tests(), isEmpty);
  });

  group('sets that differ', () {
    // As many sets and the same heaviest one as in the plan "Push".
    final own = SetGoals.each(const [
      Effort(weightGrams: 60000, reps: 12),
      Effort(weightGrams: 70000, reps: 10),
      Effort(weightGrams: 80000, reps: 8),
      Effort(weightGrams: 80000, reps: 8),
    ]);
    Future<void> make(SetGoals goals, {String plan = 'Push'}) async {
      final push = await row('$plan $_bench');
      await PlanEditor(database, now: () => now).changeExercise(
        PlanExercise(
          id: push.id,
          planId: push.planId,
          exerciseId: push.exerciseId,
          position: push.position,
          sets: goals.sets,
          target: goals.target,
          restSeconds: push.restSeconds,
        ),
        goals: goals,
      );
    }

    Future<List<Effort>> goals([String plan = 'Push']) async =>
        (await database.read.withGoals(await row('$plan $_bench'))).goals.each;
    Matcher are(List<Effort> all) => pairwiseCompare<Effort, Effort>(
      all,
      (a, b) => a.isSameAs(b),
      'the same goals as',
    );

    test(
      'there is nothing to try, and another exercise is asked about',
      () async {
        await fillFlat();
        await make(own);
        final it = await read();
        expect(it.suggestions, isEmpty);
        expect(it.setsDiffer, isTrue);
        expect(await question('$_bench.15'), isNull);
        // Both in one workout; the bench press would come first.
        await database.write((it) async {
          await train(it, 'squat', flat);
          await it.change(WorkoutExercises.table, 'squat.15', [
            WorkoutExercises.workoutId('$_bench.15'),
            WorkoutExercises.position(1),
          ]);
        });
        expect((await question('$_bench.15'))?.exercise.exercise.id, 'squat');
        await make(SetGoals.same(4, own.target));
        expect((await read()).suggestions, isNotEmpty);
        expect((await question('$_bench.15'))?.exercise.exercise.id, _bench);
      },
    );

    test('nothing begins if they are made while the page is open', () async {
      await fillFlat();
      final seen = (await read()).suggestions.first;
      await make(own);
      expect(await store.start(_bench, seen), isNull);
      expect(await tests(), isEmpty);
      expect((await row('Chest $_bench')).sets, 3);
    });

    for (final (index, change) in [
      (0, ProgressChange.moreSets),
      (1, ProgressChange.moreWeight),
    ]) {
      test('made during a test of ${change.name}, they stay', () async {
        await fillFlat();
        final undoStart = await start(index);
        expect((await read()).back.isExact, isTrue);
        // The heaviest set and the number of sets are those of the test.
        final after = await row('Push $_bench');
        final mine = SetGoals.each([
          const Effort(weightGrams: 60000, reps: 12),
          for (var place = 2; place <= after.sets; place++) after.target,
        ]);
        expect(mine.target.isSameAs(after.target), isTrue);
        await make(mine);
        final it = await read();
        expect(it.back.changedByUser, ['Push']);
        expect(it.back.changes.map((it) => it.planName), ['Chest']);
        expect(it.back.isExact, isFalse);

        final undoEnd = await store.end(it.test!, goBack: true);
        expect(await goals(), are(mine.each));
        expect((await row('Chest $_bench')).sets, 3);
        // Going back is undone, but not over what was made since.
        await make(own, plan: 'Chest');
        await undoEnd();
        expect(await goals(), are(mine.each));
        expect(await goals('Chest'), are(own.each));
        expect((await read()).back.changes, isEmpty);
        await undoStart();
        expect(await goals(), are(mine.each));
        expect(await goals('Chest'), are(own.each));
        expect(await tests(), isEmpty);
      });
    }

    test('the same again, as the test left them: going back works', () async {
      await fillFlat();
      await start(1);
      final after = await row('Push $_bench');
      await make(own);
      await make(SetGoals.same(after.sets, after.target));
      final it = await read();
      expect(it.back.isExact, isTrue);
      await store.end(it.test!, goBack: true);
      expect(await goals(), are([for (var i = 0; i < 4; i++) own.target]));
    });
  });

  test('a second test of the same exercise can not begin', () async {
    await fillFlat();
    final seen = (await read()).suggestions.first;
    expect(await store.start(_bench, seen), isNotNull);
    expect(await store.start(_bench, seen), isNull);
    expect((await row('Push $_bench')).sets, 5);
  });

  test('another exercise can, and hears of the first', () async {
    await fillFlat();
    await database.write((it) => train(it, 'squat', flat));
    await start();
    final squat = await read('squat');
    expect(squat.suggestions, isNotEmpty);
    expect(squat.alsoTested.single.id, _bench);
  });

  test('a test from a clock that was ahead is cleared away', () async {
    await fillFlat();
    now = daysBefore(-300);
    await database.write((it) => addTest(it, daysAgo: -300));
    now = today;
    expect((await read()).test, isNull);
    await start();
    goTo(310);
    expect((await read()).test!.records, hasLength(2));
    expect(
      (await tests()).where((it) => it.decision == 'wrong_clock'),
      hasLength(1),
    );
  });

  test('where something hurts nothing is suggested', () async {
    await fillFlat();
    await database.write(
      (it) => it.add(
        CarefulWiths.table,
        const CarefulWith(
          id: 'c',
          region: 'shoulder',
          sinceDay: '2026-12-01',
          untilDay: '2026-12-31',
        ),
      ),
    );
    expect((await read()).suggestions, isEmpty);
    expect(await question('$_bench.15'), isNull);
    goTo(3);
    expect((await read()).suggestions, isNotEmpty);
    // Pain as the reason for a fall stops it for this exercise.
    await database.write(
      (it) => it.add(
        ProgressAnswers.table,
        ProgressAnswer(
          id: 'a',
          exerciseId: _bench,
          question: QuestionKind.whyWeaker.stored,
          answer: WeakerReason.pain.stored,
          asked: daysBefore(20),
        ),
      ),
    );
    expect((await read()).suggestions, isEmpty);
  });

  test('a muscle with a lot of sets gets fewer first', () async {
    await database.write((it) async {
      await train(it, _bench, flat, sets: 21);
      // The last two weeks have two workouts, so 21 sets a week.
      for (final index in [14, 15]) {
        await it.add(
          MuscleUses.ofWorkouts,
          MuscleUse('$_bench.$index', TrainedMuscle.chest, MuscleRole.main),
        );
      }
    });
    final it = await read();
    expect(it.isTooMuch, isTrue);
    expect(it.suggestions.first.change, ProgressChange.fewerSets);
  });

  group('the question after a workout', () {
    test('comes for an exercise of it, and rests after an answer', () async {
      await fillFlat();
      final asked = (await question('$_bench.15'))!;
      expect(asked.kind, QuestionKind.tryChange);
      expect(asked.exercise.exercise.id, _bench);
      await store.putOff(QuestionKind.tryChange, _bench);
      expect(await question('$_bench.15'), isNull);
      goTo(7);
      expect(await question('$_bench.15'), isNotNull);
      await store.isFine(_bench);
      goTo(16);
      expect(await question('$_bench.15'), isNull);
      // Whoever looks for it still finds it.
      expect((await read()).suggestions, isNotEmpty);
    });

    test('not for an exercise that was not done', () async {
      await fillFlat();
      await database.write((it) => train(it, 'squat', const [(0, 80, 8)]));
      expect(await question('squat.0'), isNull);
    });

    test('a falling exercise comes before one that stands still', () async {
      await fillFlat();
      await database.write((it) async {
        await train(it, 'romanian_deadlift', falling);
        await it.change(WorkoutExercises.table, 'romanian_deadlift.13', [
          WorkoutExercises.workoutId('$_bench.15'),
        ]);
      });
      final asked = (await question('$_bench.15'))!;
      expect(asked.kind, QuestionKind.whyWeaker);
      expect(asked.exercise.exercise.id, 'romanian_deadlift');
      await store.putOff(QuestionKind.whyWeaker, 'romanian_deadlift');
      expect((await question('$_bench.15'))!.kind, QuestionKind.tryChange);
    });

    test('a test that is over comes after any workout, and can wait', () async {
      await database.write((it) async {
        await addPlan(it, 'Push', sets: 5);
        await trainAroundTest(it);
        await addTest(it, daysAgo: 56);
        await train(it, 'squat', const [(0, 80, 8)]);
      });
      expect((await question('squat.0'))!.kind, QuestionKind.testResult);
      await store.putOff(QuestionKind.testResult, _bench);
      expect(await question('squat.0'), isNull);
      goTo(7);
      expect((await question('squat.0'))!.kind, QuestionKind.testResult);
      await store.end((await read()).test!, goBack: false);
      expect(await question('squat.0'), isNull);
    });

    test('after a test the next suggestion waits six weeks', () async {
      await fillFlat();
      final undo = await start();
      await store.end((await read()).test!, goBack: true);
      expect(await question('$_bench.15'), isNull);
      await undo();
      expect((await read()).suggestions, isNotEmpty);
    });
  });

  test('nobody is asked twice when the clock of the phone goes back', () async {
    await fillFlat();
    now = Moment(today.utc.add(const Duration(days: 400)), offsetMinutes: 60);
    await store.isFine(_bench);
    now = today;
    expect(await question('$_bench.15'), isNotNull);
  });
}
