// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/new_id.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/share/share_file.dart';
import 'package:jolokilo/data/share/share_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/plans/plan_library.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';

import '../../plans/editor/samples.dart';
import '../../support/services.dart';
import '../support.dart' show contents;
import 'support.dart';

void main() {
  var minutes = 0;
  Moment now() => Moment(
    DateTime.utc(2031, 5, 6, 7).add(Duration(minutes: minutes++)),
    offsetMinutes: 60,
  );

  /// A phone with its own database.
  Future<AppServices> phone([Future<void> Function(Writer)? fill]) async {
    final folder = Directory.systemTemp.createTempSync('jolokilo');
    final services = await servicesIn(folder, now: now);
    addTearDown(() async {
      await services.database.close();
      folder.deleteSync(recursive: true);
    });
    if (fill != null) await services.database.write(fill);
    return services;
  }

  Future<void> fillPyramids(Writer writer) async {
    await fillEditorPlans(writer);
    await fillDifferentSets(writer);
  }

  ShareStore storeOf(AppServices it) => ShareStore(it.database, now: now);

  Future<SharedPlans> sent(
    SharedPlans plans,
    AppServices to, {
    bool withWeights = true,
  }) async => readShared(
    writeShared(withWeights ? plans : plans.withoutWeights()),
    kinds: await storeOf(to).kinds(),
  );

  Future<Plan> planNamed(AppServices it, String name) async =>
      (await it.database.read.all(
        Plans.table,
        where: [Plans.name(name)],
      )).single;

  Future<List<Exercise>> own(AppServices it, {Bin bin = Bin.without}) async => [
    for (final exercise in await it.database.read.all(
      Exercises.table,
      bin: bin,
    ))
      if (exercise.isOwn) exercise,
  ];

  /// The user sets this weight and turns "Use this weight in all my plans" on.
  Future<void> useInAllPlans(
    AppServices it,
    String id, {
    required int grams,
  }) async {
    final row = (await it.database.read.one(PlanExercises.table, id))!;
    await PlanEditor(it.database, now: now).changeExercise(
      PlanExercise(
        id: id,
        planId: row.planId,
        exerciseId: row.exerciseId,
        position: row.position,
        sets: row.sets,
        target: Effort(weightGrams: grams, reps: row.target.reps),
        restSeconds: row.restSeconds,
        weightInAllPlans: true,
      ),
    );
  }

  test('a folder gets to another phone as it was', () async {
    final sender = await phone(fillPyramids);
    final plans = (await storeOf(sender).folder('split'))!;
    // Not the one in the archive.
    expect([for (final it in plans.plans) it.name], ['Push', 'Full body']);

    final receiver = await phone();
    final read = await sent(plans, receiver);
    final (:undo, :name, :current) = await storeOf(receiver).add(read);
    expect(name, 'My split');
    final folder = (await receiver.database.read.all(Folders.table)).single;
    // It is the only one, so it is what the user trains now.
    expect((folder.name, folder.isCurrent, current), ('My split', true, true));
    expect(textOf((await storeOf(receiver).folder(folder.id))!), textOf(plans));
    expect(textOf(plans), contains(contains('60000 12 null | 70000 10 null')));
  });

  test('"Training now" stays where it is, also after Undo', () async {
    final sender = await phone(fillPyramids);
    final receiver = await phone(
      (it) async => it.add(
        Folders.table,
        const Folder(id: 'f', name: 'Mine', position: 0, isCurrent: true),
      ),
    );
    final plans = (await storeOf(sender).folder('split'))!;
    final (:undo, name: _, :current) = await storeOf(receiver)
        .add(await sent(plans, receiver));
    expect(current, isFalse);
    Future<PlanLibrary> library() => PlanStore(receiver.database).read();
    expect((await library()).current!.id, 'f');
    expect((await library()).others.single.name, 'My split');
    await undo();
    expect((await library()).current!.id, 'f');
    expect((await library()).others, isEmpty);
  });

  test('a single plan goes to those without a folder, with its own '
      'exercise', () async {
    final sender = await phone(fillPyramids);
    final plans = (await storeOf(sender).plan('kinds'))!;
    final receiver = await phone(
      (it) async => it.add(
        Folders.table,
        const Folder(id: 'f', name: 'Mine', position: 0, isCurrent: true),
      ),
    );
    final store = storeOf(receiver);
    final read = await sent(plans, receiver);
    expect((await store.look(read)).newExercises, hasLength(1));
    await store.add(read);

    final library = await PlanStore(receiver.database).read();
    final line = library.withoutFolder.single;
    expect((line.plan.name, line.exercises), (plans.plans.single.name, 3));
    expect(textOf((await store.plan(line.plan.id))!), textOf(plans));
    final exercise = (await own(receiver)).single;
    expect(exercise.id, isNot('own'));
    final known = await receiver.database.knownExercise(
      exercise.id,
      await receiver.exerciseList,
    );
    expect(known!.muscles, {TrainedMuscle.neck: MuscleRole.main});

    // The second time it has the exercise already, and the plan gets a number.
    final (:name, :newExercises) = await store.look(read);
    expect((name, newExercises.length), ('${line.plan.name} 2', 0));
    expect((await store.add(read)).name, name);
    expect(await own(receiver), hasLength(1));
  });

  test('numbers that do not fit the exercise are left out, so that the file '
      'can be read', () async {
    final sender = await phone((writer) async {
      await fillPyramids(writer);
      for (final (position, id) in ['pull_up', 'plank', 'squat'].indexed) {
        await writer.add(
          PlanExercises.table,
          PlanExercise(
            id: 'odd$position',
            planId: 'empty',
            exerciseId: id,
            position: position,
            sets: 2,
            target: const Effort(weightGrams: 5000, reps: 7),
            restSeconds: 60,
          ),
        );
      }
    });
    final plans = (await storeOf(sender).plan('empty'))!;
    expect(textOf(await sent(plans, sender)), [
      'plan Nothing in it',
      '  pull_up, rest 60: null 7 null | null 7 null',
      '  plank, rest 60: null null 30 | null null 30',
      '  squat, rest 60: 5000 7 null | 5000 7 null',
    ]);
  });

  test('without weights nothing in the file says one', () async {
    final sender = await phone(fillPyramids);
    final receiver = await phone();
    final read = await sent(
      (await storeOf(sender).folder('split'))!,
      receiver,
      withWeights: false,
    );
    await storeOf(receiver).add(read);
    expect(
      await receiver.database.read.sql(
        'SELECT 1 FROM plan_exercise WHERE weight_g IS NOT NULL '
        'UNION ALL SELECT 1 FROM plan_set_goal WHERE weight_g IS NOT NULL',
      ),
      isEmpty,
    );
    // Sets that differed only by their weight are the same now.
    final text = textOf(read);
    expect(
      text,
      contains(
        '  bench_press, rest 120: null 12 null | null 10 null | null 8 null | null 10 null',
      ),
    );
    expect(
      text,
      contains(
        '  overhead_press, rest 120: null 8 null | null 8 null | null 8 null',
      ),
    );
  });

  test(
    'an exercise with another kind or other muscles is another one',
    () async {
      final receiver = await phone();
      Future<String> make(
        String name,
        ExerciseKind kind,
        TrainedMuscle muscle,
      ) => receiver.database.addOwnExercise(
        name: name,
        kind: kind,
        muscles: {muscle: MuscleRole.main},
      );
      OwnShared wanted(String name) => OwnShared(
        name: name,
        kind: ExerciseKind.reps,
        muscles: const {TrainedMuscle.abs: MuscleRole.main},
      );
      await make('A', ExerciseKind.seconds, TrainedMuscle.abs);
      await make('A', ExerciseKind.reps, TrainedMuscle.chest);
      final binned = await make('B', ExerciseKind.reps, TrainedMuscle.abs);
      await receiver.database.binOwnExercise(binned, now: now().utc);
      // Typed with two spaces, which no file has.
      final same = await make('C  c', ExerciseKind.reps, TrainedMuscle.abs);

      SharedExercise once(OwnShared it) => SharedExercise(
        it,
        goals: const SetGoals.same(3, Effort(reps: 8)),
        restSeconds: 60,
      );
      final plans = SharedPlans(
        plans: [
          SharedPlan('P', [
            for (final name in ['A', 'B', 'C c', 'A']) once(wanted(name)),
          ]),
        ],
      );
      final store = storeOf(receiver);
      expect(
        [for (final it in (await store.look(plans)).newExercises) it.name],
        ['A', 'B'],
      );
      await store.add(await sent(plans, receiver));
      final rows = await receiver.database.read.all(
        PlanExercises.table,
        orderBy: 'position',
      );
      expect(rows[2].exerciseId, same);
      expect(rows[3].exerciseId, rows[0].exerciseId);
      expect(rows[1].exerciseId, isNot(binned));
      expect(await own(receiver), hasLength(5));
    },
  );

  test('"Use this weight in all my plans" takes nothing from a file', () async {
    final sender = await phone(fillEditorPlans);
    final shared = (await storeOf(sender).folder('split'))!;
    final receiver = await phone(fillEditorPlans);
    final editor = PlanEditor(receiver.database, now: now);
    await useInAllPlans(receiver, 'push_bench_press', grams: 82500);
    final row = (await receiver.database.read.one(
      PlanExercises.table,
      'full_bench_press',
    ))!;
    await editor.changeExercise(
      PlanExercise(
        id: row.id,
        planId: row.planId,
        exerciseId: row.exerciseId,
        position: row.position,
        sets: 3,
        target: const Effort(weightGrams: 60000, reps: 10),
        restSeconds: 120,
        weightInAllPlans: true,
      ),
    );
    final before = await contents(receiver.database);
    Future<List<PlanExercise>> benches(String folder) async => [
      for (final row in await receiver.database.read.sql(
        'SELECT e.* FROM plan_exercise e JOIN plan p ON p.id = e.plan_id '
        "JOIN folder f ON f.id = p.folder_id WHERE exercise_id = 'bench_press' "
        'AND f.name = ? AND p.archived_utc_ms IS NULL ORDER BY p.position',
        [folder],
      ))
        PlanExercises.table.recordOf(row),
    ];

    // With the weights of the sender: his in the new plans, mine in mine.
    final first = await storeOf(receiver).add(await sent(shared, receiver));
    expect(
      [for (final it in await benches('My split 2')) it.target.weightGrams],
      [80000, 70000],
    );
    expect(
      [for (final it in await benches('My split')) it.target.weightGrams],
      [82500, 60000],
    );
    // The switch belongs to the exercise, so the new places have it, too.
    expect(
      (await benches('My split 2')).every((it) => it.weightInAllPlans),
      isTrue,
    );
    await first.undo();
    expect(await contents(receiver.database), before);

    // Without them each new place gets my own, as every new exercise does.
    await storeOf(receiver)
        .add(await sent(shared, receiver, withWeights: false));
    expect(
      [for (final it in await benches('My split 2')) it.target.weightGrams],
      [82500, 82500],
    );
  });

  test('the weights of a friend do not come up in my next plans', () async {
    final receiver = await phone(fillEditorPlans);
    final editor = PlanEditor(receiver.database, now: now);
    Future<PlanExercise> row(String id) async =>
        (await receiver.database.read.one(PlanExercises.table, id))!;

    Future<int?> next(String exercise) async {
      final id = newId();
      await editor.addExercise('empty', exercise, id: id);
      final grams = (await row(id)).target.weightGrams;
      await editor.removeExercise(id);
      return grams;
    }

    Future<Plan> added(SharedPlans plans) async => planNamed(
      receiver,
      (await storeOf(receiver).add(await sent(plans, receiver))).name,
    );
    SharedPlans friends(String exercise) => SharedPlans(
      plans: [
        SharedPlan('Strong', [
          SharedExercise(
            ListedShared(exercise),
            goals: const SetGoals.same(3, Effort(weightGrams: 200000, reps: 3)),
            restSeconds: 60,
          ),
        ]),
      ],
    );
    // The switch is on before the file comes, and after it.
    await useInAllPlans(receiver, 'push_bench_press', grams: 82500);
    final his = await added(friends('bench_press'));
    expect(await next('bench_press'), 82500);
    await added(friends('squat'));
    await useInAllPlans(receiver, 'full_squat', grams: 102500);
    expect(await next('squat'), 102500);

    // In a copy of his plan they are still his.
    await PlanStore(
      receiver.database,
      now: now,
    ).copyPlan(his.id, nameOf: (name, number) => '$name $number copied');
    expect(await next('bench_press'), 82500);
    // Nor do they come into a plan from the next file.
    final more = await added(friends('bench_press').withoutWeights());
    final stored = (await receiver.database.read.all(
      PlanExercises.table,
      where: [PlanExercises.planId(more.id)],
    )).single;
    expect(stored.target.weightGrams, 82500);
    expect(stored.numbersChanged, isNotNull);
  });

  test('the largest file with the same exercise everywhere is stored '
      'quickly', () async {
    final receiver = await phone(fillEditorPlans);
    await useInAllPlans(receiver, 'push_bench_press', grams: 82500);
    for (final hasWeights in [true, false]) {
      final exercise = SharedExercise(
        const ListedShared('bench_press'),
        goals: SetGoals.each([
          for (var i = 0; i < 5; i++)
            Effort(weightGrams: hasWeights ? 100000 + i * 1000 : null, reps: 8),
        ]),
        restSeconds: 60,
      );
      final read = await sent(
        SharedPlans(
          folder: 'All',
          plans: [
            for (var i = 0; i < ShareLimits.plans; i++)
              SharedPlan('$i', List.filled(10, exercise)),
          ],
        ),
        receiver,
      );
      final watch = Stopwatch()..start();
      final (:undo, name: _, current: _) = await storeOf(receiver).add(read);
      final time = watch.elapsed;
      if (Platform.environment.containsKey('SHOW_TIMES')) {
        // ignore: avoid_print
        print('with weights: $hasWeights, stored in $time');
      }
      // Far below a second. Once it was two minutes.
      expect(time, lessThan(const Duration(seconds: 15)));
      if (hasWeights) await undo();
    }
    // As many exercises of the sender as fit, each with every muscle.
    final own = await sent(
      SharedPlans(
        plans: [
          SharedPlan('P', [
            for (var i = 0; i < ShareLimits.exercises; i++)
              SharedExercise(
                OwnShared(
                  name: '$i',
                  kind: ExerciseKind.reps,
                  muscles: {
                    for (final it in TrainedMuscle.values) it: MuscleRole.main,
                  },
                ),
                goals: SetGoals.each([
                  for (var i = 1; i <= 5; i++) Effort(reps: i),
                ]),
                restSeconds: 60,
              ),
          ]),
        ],
      ),
      receiver,
    );
    final ownWatch = Stopwatch()..start();
    await storeOf(receiver).add(own);
    if (Platform.environment.containsKey('SHOW_TIMES')) {
      // ignore: avoid_print
      print('own exercises, stored in ${ownWatch.elapsed}');
    }
    expect(ownWatch.elapsed, lessThan(const Duration(seconds: 15)));
    // Adding one more by hand is not slow either.
    final watch = Stopwatch()..start();
    await PlanEditor(
      receiver.database,
      now: now,
    ).addExercise('empty', 'bench_press', id: 'x');
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('whatever comes, nothing that was there changes, and "Undo" takes '
      'exactly it back', () async {
    final random = Random(118);
    final receiver = await phone(fillPyramids);
    final store = storeOf(receiver);
    final kinds = await store.kinds();
    for (var i = 0; i < 40; i++) {
      final before = (await contents(receiver.database)).split('\n');
      final plans = randomPlans(
        random,
        kinds: {
          for (final key in ['bench_press', 'squat', 'pull_up', 'plank'])
            key: kinds[key]!,
        },
      );
      final read = await sent(plans, receiver);
      final looked = await store.look(read);
      final (:undo, :name, current: _) = await store.add(read);
      expect(name, looked.name);
      final after = (await contents(receiver.database)).split('\n').toSet();
      expect(before.where((it) => !after.contains(it)), isEmpty);
      if (random.nextBool()) {
        await undo();
        expect((await contents(receiver.database)).split('\n'), before);
        // A second time it does nothing.
        await undo();
        expect((await contents(receiver.database)).split('\n'), before);
      }
    }
    expect(
      await receiver.database.read.sql('PRAGMA foreign_key_check'),
      isEmpty,
    );
  });

  test('if one part can not be stored, nothing is', () async {
    final receiver = await phone(fillPyramids);
    final before = await contents(receiver.database);
    SharedExercise of(ExerciseShared it) => SharedExercise(
      it,
      goals: const SetGoals.same(3, Effort(reps: 8)),
      restSeconds: 60,
    );
    await expectLater(
      storeOf(receiver).add(
        SharedPlans(
          folder: 'F',
          plans: [
            SharedPlan('P', [
              of(
                const OwnShared(
                  name: 'New',
                  kind: ExerciseKind.reps,
                  muscles: {TrainedMuscle.abs: MuscleRole.main},
                ),
              ),
              of(const ListedShared('not_there')),
            ]),
          ],
        ),
      ),
      throwsA(anything),
    );
    expect(await contents(receiver.database), before);
  });

  group('"Undo" after the user did something with it', () {
    late AppServices receiver;
    late ShareStore store;
    late Undo undo;
    late Plan plan;

    setUp(() async {
      final sender = await phone(fillPyramids);
      await PlanStore(sender.database).movePlan('kinds', folderId: 'split');
      receiver = await phone();
      store = storeOf(receiver);
      final read = await sent(
        (await storeOf(sender).folder('split'))!,
        receiver,
      );
      undo = (await store.add(read)).undo;
      plan = await planNamed(
        receiver,
        'Oberkörperkräftigung mit Schulterdrücken am Morgen',
      );
    });

    test('a changed plan goes to the bin with its folder', () async {
      await PlanStore(receiver.database, now: now).renamePlan(plan.id, 'Mine');
      await undo();
      expect((await PlanStore(receiver.database).read()).isEmpty, isTrue);
      final things = await BinStore(receiver.database, now: now).read();
      expect(things.things, hasLength(2), reason: 'the folder and an exercise');
      final folder = things.things.firstWhere(
        (it) => it.key.startsWith('folder'),
      );
      await BinStore(receiver.database, now: now).bringBack(folder);
      final library = await PlanStore(receiver.database).read();
      expect(library.plansIn(library.folders.single.id), hasLength(3));
      expect(library.plan(plan.id)!.plan.name, 'Mine');
    });

    test('a workout keeps its plan and its exercise', () async {
      final workouts = WorkoutService(receiver.database, now: now);
      await workouts.start(plan.id, nameOf: (it) => it.id);
      final open = (await workouts.running())!.open!;
      await workouts.log(
        open.exercise.id,
        place: 1,
        entry: const SetEntry(Effort(weightGrams: 50000, reps: 8)),
      );
      await undo();
      final running = (await workouts.running())!;
      expect(running.workout.planId, plan.id);
      expect(running.exercises, hasLength(3));
      expect(await own(receiver), hasLength(1));
      expect((await PlanStore(receiver.database).read()).isEmpty, isTrue);
    });

    test('an exercise another plan uses stays', () async {
      final other = await PlanStore(receiver.database).addFolder('Other');
      final mine = await PlanStore(receiver.database)
          .addPlan('Mine', folderId: other);
      await PlanEditor(receiver.database)
          .addExercise(mine, (await own(receiver)).single.id, id: 'x');
      await undo();
      expect(await own(receiver), hasLength(1));
      final library = await PlanStore(receiver.database).read();
      expect(library.plansIn(other).single.plan.id, mine);
      expect(library.folders.single.id, other);
    });

    test('a folder with something else in it stays', () async {
      final mine = await PlanStore(receiver.database)
          .addPlan('Mine', folderId: plan.folderId);
      await undo();
      final library = await PlanStore(receiver.database).read();
      expect(library.plansIn(plan.folderId!).single.plan.id, mine);
    });

    test(
      'a workout keeps its folder, also when its plan has left it',
      () async {
        final plans = PlanStore(receiver.database, now: now);
        final other = await plans.addFolder('Other');
        final mine = await plans.addPlan('Mine', folderId: plan.folderId);
        await PlanEditor(receiver.database)
            .addExercise(mine, 'bench_press', id: 'x');
        final workouts = WorkoutService(receiver.database, now: now);
        await workouts.start(mine, nameOf: (it) => it.id);
        final running = (await workouts.running())!;
        await workouts.log(
          running.open!.exercise.id,
          place: 1,
          entry: const SetEntry(Effort(weightGrams: 50000, reps: 8)),
        );
        expect(await workouts.finish(running.workout.id), FinishOutcome.saved);
        await plans.movePlan(mine, folderId: other);
        await undo();
        final workout = (await receiver.database.read.all(Workouts.table))
            .single;
        expect(workout.folderId, plan.folderId);
        expect((await plans.read()).folders.single.id, other);
        final things = await BinStore(receiver.database, now: now).read();
        expect(things.things.any((it) => it.key.startsWith('folder')), isTrue);
      },
    );

    test('what is in the bin already stays there', () async {
      await PlanStore(receiver.database, now: now).binFolder(plan.folderId!);
      await undo();
      expect(
        await receiver.database.read.all(Plans.table, bin: Bin.only),
        hasLength(3),
      );
      // Only the exercise that nobody uses has followed.
      expect(await own(receiver), isEmpty);
      expect(await own(receiver, bin: Bin.only), hasLength(1));
    });
  });

  test('a workout with a pyramid from a file', () async {
    final sender = await phone(fillPyramids);
    final receiver = await phone();
    await storeOf(receiver)
        .add(await sent((await storeOf(sender).folder('split'))!, receiver));
    final workouts = WorkoutService(receiver.database, now: now);
    final plan = await planNamed(receiver, 'Push');
    final outcome = await workouts.start(plan.id, nameOf: (it) => it.id);
    expect(outcome, isA<WorkoutStarted>());

    ExerciseView view(WorkoutView it) => it.open!;
    for (final (place, goal) in const [
      (60000, 12),
      (70000, 10),
      (80000, 8),
      (70000, 10),
    ].indexed) {
      final it = view((await workouts.running())!);
      expect(it.goalsDiffer, isTrue);
      expect(
        (it.next.numbers.weightGrams, it.next.numbers.reps),
        goal,
        reason: 'set ${place + 1}',
      );
      await workouts.log(
        it.exercise.id,
        place: it.next.place,
        entry: SetEntry(it.next.numbers),
      );
    }
    final id = (await workouts.running())!.workout.id;
    expect(await workouts.finish(id), FinishOutcome.saved);
    // It is the plan's, so the next time knows this one.
    await workouts.start(plan.id, nameOf: (it) => it.id);
    final next = view((await workouts.running())!);
    expect(next.lastTime!.isElsewhere, isFalse);
    expect(next.lastTime!.sets, hasLength(4));
  });

  test('nothing else of the sender ever gets into a file', () async {
    const mark = 'PRIVATE';
    final sender = await phone(fillPyramids);
    final database = sender.database;
    final workouts = WorkoutService(database, now: now);
    await workouts.start('push', nameOf: (it) => it.id);
    final open = (await workouts.running())!.open!;
    await workouts.log(
      open.exercise.id,
      place: 1,
      entry: const SetEntry(Effort(weightGrams: 77770, reps: 7)),
    );
    await database.write((it) async {
      await it.setSetting('language', mark);
      await it.setSetting('ai', mark);
      await it.add(
        BodyParts.table,
        const BodyPart(
          id: mark,
          ownName: mark,
          unit: BodyUnit.millimetres,
          position: 0,
        ),
      );
      await it.add(
        Measurements.table,
        Measurement(
          id: '${mark}m',
          bodyPartId: mark,
          value: 77771,
          when: now(),
        ),
      );
      await it.add(
        CarefulWiths.table,
        const CarefulWith(id: mark, region: mark, sinceDay: '2031-01-01'),
      );
      await it.add(
        ProgressAnswers.table,
        ProgressAnswer(
          id: mark,
          exerciseId: 'bench_press',
          question: mark,
          answer: mark,
          asked: now(),
        ),
      );
      await it.add(
        CardioEntries.table,
        CardioEntry(
          id: mark,
          activity: mark,
          when: now(),
          durationSeconds: 77772,
          note: mark,
        ),
      );
      await it.add(
        BackupRuns.table,
        BackupRun(id: mark, place: mark, when: now()),
      );
      await it.add(
        Exercises.table,
        const Exercise(id: mark, ownName: mark, kind: ExerciseKind.reps),
      );
      await it.add(
        Folders.table,
        const Folder(id: mark, name: mark, position: 9),
      );
      for (final (index, (archived, deleted)) in const [
        (true, false),
        (false, true),
      ].indexed) {
        await it.add(
          Plans.table,
          Plan(
            id: '$mark$index',
            folderId: 'split',
            name: mark,
            position: 0,
            created: now().utc,
            archived: archived ? now().utc : null,
            deletion: deleted ? Deletion(now().utc) : null,
          ),
        );
      }
      // Notes, and every id, wherever they are.
      await it.run("UPDATE workout SET note = '$mark', plan_name = '$mark'");
      await it.run("UPDATE workout_exercise SET note = '$mark'");
      await it.run("UPDATE logged_set SET note = '$mark'");
      await it.run('UPDATE plan SET times_per_week = 5');
    });
    await workouts.finish((await workouts.running())!.workout.id);

    final store = storeOf(sender);
    for (final plans in [
      (await store.folder('split'))!,
      (await store.plan('push'))!,
      (await store.plan('kinds'))!,
    ]) {
      for (final file in [plans, plans.withoutWeights()]) {
        final text = utf8.decode(writeShared(file));
        expect(text, isNot(contains(mark)));
        expect(text, isNot(contains('7777')));
        expect(text, isNot(contains('2031')), reason: 'no date');
        expect(text, isNot(contains(RegExp('[0-9a-f]{32}'))), reason: 'no id');
        // And nothing that nobody thought of: these fields and no others.
        final fields = <String>{};
        void walk(Object? json) {
          if (json is List<Object?>) json.forEach(walk);
          if (json is! Map<String, Object?>) return;
          fields.addAll(json.keys);
          json.values.forEach(walk);
        }

        walk(jsonDecode(text));
        expect(
          fields.difference({
            'format', 'format_version', 'folder', 'plans', 'name', //
            'exercises', 'exercise', 'own_exercise', 'sets', 'reps',
            'duration_s', 'rest_s', 'own_exercises', 'kind', 'muscles', 'neck',
            if (file == plans) 'weight_g',
          }),
          isEmpty,
        );
      }
    }
  });

  test(
    'a plan or folder in the bin is not shared, one in the archive is',
    () async {
      final sender = await phone(fillEditorPlans);
      final store = storeOf(sender);
      expect((await store.plan('old'))!.plans.single.name, 'Old push');
      expect((await store.plan('empty'))!.hasExercises, isFalse);
      final plans = PlanStore(sender.database, now: now);
      await plans.binPlan('push');
      expect((await store.folder('split'))!.plans, hasLength(1));
      await plans.binFolder('split');
      for (final it in [
        await store.plan('push'),
        await store.folder('split'),
        await store.plan('nobody'),
      ]) {
        expect(it, isNull);
      }
    },
  );

  test('the example in the docs is a file as the app makes it', () async {
    final page = File('docs/SHARE_FORMAT.md').readAsStringSync();
    final example = RegExp(
      r'```json\n(.*?)```',
      dotAll: true,
    ).firstMatch(page)![1]!;
    final receiver = await phone();
    final read = readShared(
      utf8.encode(example),
      kinds: await storeOf(receiver).kinds(),
    );
    expect(jsonDecode(utf8.decode(writeShared(read))), jsonDecode(example));
    for (final MapEntry(key: what, value: number) in {
      'plans': ShareLimits.plans,
      'exercises': ShareLimits.exercises,
      'sets in all': ShareLimits.sets,
      'sets of one exercise': ShareLimits.setsOfExercise,
      'letters': ShareLimits.nameLetters,
      'grams': ShareLimits.grams,
      'repetitions or seconds': ShareLimits.amount,
      'seconds of rest': ShareLimits.restSeconds,
    }.entries) {
      expect(page, contains('$number $what'));
    }
  });
}
