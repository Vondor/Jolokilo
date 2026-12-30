// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../../plans/sample_plans.dart';
import '../../support/services.dart';
import '../support.dart';

void main() {
  late Directory folder;
  late JolokiloDatabase database;
  late PlanStore store;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = (await servicesIn(folder)).database;
    await database.write(fillPlans);
    store = PlanStore(database);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<List<String>> plansIn(String folder) async => [
    for (final it in (await store.read()).plansIn(folder)) it.plan.id,
  ];
  Future<List<String>> folders() async => [
    for (final it in (await store.read()).folders) it.id,
  ];
  Future<Plan> plan(String id) async =>
      (await database.read.one(Plans.table, id))!;
  Future<Folder> folderOf(String id) async =>
      (await database.read.one(Folders.table, id))!;

  test('reads what the list shows', () async {
    final library = await store.read();
    expect(library.current!.name, 'Push Pull Legs');
    final push = library.plansIn('ppl').first;
    expect((push.plan.name, push.exercises, push.sets), ('Push', 5, 16));
    expect(library.archive, hasLength(14));
    expect(library.archive.first.lastDone, '2026-08-30');
    expect(library.archive.last.lastDone, '2019-11-08');
    expect(library.oldestYear, 2019);
  });

  test('a workout in the bin does not count as last done', () async {
    await database.write(
      (writer) => writer.change(Workouts.table, 'w_cut', [
        Workouts.deletion(Deletion(DateTime.now())),
      ]),
    );
    expect((await store.read()).plan('cut')!.lastDone, isNull);
  });

  test('a workout without a set does not count as last done', () async {
    await database.write(
      (writer) => writer.change(LoggedSets.table, 's_cut', [
        LoggedSets.deletion(Deletion(DateTime.now())),
      ]),
    );
    expect((await store.read()).plan('cut')!.lastDone, isNull);
  });

  test('one tap back after every step leaves everything as it was', () async {
    final before = await contents(database);
    for (final (name, step) in <(String, Future<Undo> Function())>[
      ('train now', () => store.trainNow('home')),
      ('current folder to the bin', () => store.binFolder('ppl')),
      ('folder with old plans to the bin', () => store.binFolder('holiday')),
      ('plan to the bin', () => store.binPlan('push')),
      ('move', () => store.movePlan('push', folderId: 'home')),
      ('archive', () => store.archivePlan('push')),
      ('bring back', () async => (await store.bringBack('first')).undo),
    ]) {
      final undo = await step();
      expect(await contents(database), isNot(before), reason: name);
      await undo();
      expect(await contents(database), before, reason: name);
    }
  });

  test('exactly one folder, or none, is "Training now"', () async {
    Future<List<String>> marked() async => [
      for (final it in await database.read.all(
        Folders.table,
        where: [Folders.isCurrent(true)],
        bin: Bin.included,
      ))
        it.id,
    ];
    await store.trainNow('home');
    expect(await marked(), ['home']);
    await store.trainNow('home');
    expect(await marked(), ['home']);
    final id = await store.addFolder('Winter', current: true);
    expect(await marked(), [id]);
    final undo = await store.binFolder(id);
    expect(await marked(), isEmpty);
    // Another one was marked meanwhile and keeps the mark.
    await store.trainNow('ppl');
    await undo();
    expect(await marked(), ['ppl']);
    expect(await folders(), contains(id));
  });

  test('taking "Training now" back when the old folder is gone', () async {
    final undo = await store.trainNow('home');
    await store.binFolder('ppl');
    await undo();
    expect((await store.read()).current, isNull);
  });

  test('a new folder is the last one; folders go up and down', () async {
    final id = await store.addFolder('Winter');
    expect(await folders(), ['ppl', 'home', 'holiday', id]);
    await store.moveFolder(id, up: true);
    expect(await folders(), ['ppl', 'home', id, 'holiday']);
    await store.moveFolder('home', up: false);
    expect(await folders(), ['ppl', id, 'home', 'holiday']);
    await store.moveFolder(id, up: true);
    expect(await folders(), ['ppl', id, 'home', 'holiday']);
    // The current one is jumped over: it is not in this part of the list.
    await store.trainNow('home');
    await store.moveFolder('holiday', up: true);
    expect(
      [for (final it in (await store.read()).others) it.id],
      ['ppl', 'holiday', id],
    );
  });

  test('new names', () async {
    await store.renameFolder('home', 'At home');
    await store.renamePlan('push', 'Chest');
    expect((await folderOf('home')).name, 'At home');
    expect((await plan('push')).name, 'Chest');
    // What was trained keeps the name it had.
    await store.renamePlan('first', 'Something else');
    final workout = await database.read.one(Workouts.table, 'w_first');
    expect(workout!.planName, 'My first plan');
  });

  test('a folder takes its plans to the bin, not those in the archive or '
      'already there, and no workout', () async {
    await store.movePlan('push', folderId: 'holiday');
    await store.binPlan('push');
    final undo = await store.binFolder('holiday');
    expect((await plan('hotel')).deletion!.withId, 'holiday');
    expect((await plan('push')).deletion!.withId, isNull);
    expect((await plan('first')).deletion, isNull);
    expect((await store.read()).archive, hasLength(14));
    expect(await database.read.all(Workouts.table), hasLength(14));
    await undo();
    expect(await plansIn('holiday'), ['hotel']);
    expect((await plan('push')).deletion, isNotNull);
  });

  test('deleted plans are only hidden', () async {
    final exercises = await database.read.all(PlanExercises.table);
    await store.binPlan('push');
    await store.binFolder('home');
    expect(
      await database.read.all(Plans.table, bin: Bin.included),
      hasLength(20),
    );
    expect(
      await database.read.all(PlanExercises.table),
      hasLength(exercises.length),
    );
  });

  test('a plan from 2019 comes back unchanged', () async {
    Future<List<Object?>> all() async => [
      Plans.table.columnsOf(await plan('first')),
      for (final it in await database.read.all(
        PlanExercises.table,
        where: [PlanExercises.planId('first')],
      ))
        PlanExercises.table.columnsOf(it),
    ];
    final before = await all();
    final (undo: _, :folder) = await store.bringBack('first');
    expect(folder!.id, 'holiday');
    (before.first! as Map)['archived_utc_ms'] = null;
    expect(await all(), before);
    expect(await plansIn('holiday'), ['hotel', 'first']);
  });

  test('a plan whose folder is gone comes back without one', () async {
    await store.binFolder('holiday');
    final (:undo, :folder) = await store.bringBack('first');
    expect(folder, isNull);
    await store.bringBack('cut');
    final library = await store.read();
    expect(
      [for (final it in library.withoutFolder) it.plan.id],
      ['first', 'cut'],
    );
    await undo();
    expect((await plan('first')).folderId, 'holiday');
    expect((await plan('first')).archived, isNotNull);
  });

  test(
    'taking a move back when the old folder is gone loses no plan',
    () async {
      final undo = await store.movePlan('push', folderId: 'home');
      expect(await plansIn('home'), ['upper', 'lower', 'push']);
      await store.binFolder('ppl');
      await undo();
      expect((await store.read()).withoutFolder.single.plan.id, 'push');
    },
  );

  test('a copy has the same exercises and stands below the plan', () async {
    String nameOf(String name, int number) => '$name (copy $number)';
    final first = await store.copyPlan('push', nameOf: nameOf);
    expect(first.name, 'Push (copy 1)');
    final second = await store.copyPlan('push', nameOf: nameOf);
    expect(second.name, 'Push (copy 2)');

    final lines = (await store.read()).plansIn('ppl');
    expect(
      [for (final it in lines) it.plan.name],
      ['Push', 'Push (copy 2)', 'Push (copy 1)', 'Pull', 'Legs'],
    );
    final copy = lines[1].plan;
    expect(copy.timesPerWeek, 2);
    expect(lines[1].lastDone, isNull);

    Future<List<Object?>> exercisesOf(String id) async => [
      for (final it in await database.read.all(
        PlanExercises.table,
        where: [PlanExercises.planId(id)],
        orderBy: 'position',
      ))
        {...PlanExercises.table.columnsOf(it)}
          ..remove('id')
          ..remove('plan_id'),
    ];
    expect(await exercisesOf(copy.id), await exercisesOf('push'));

    await second.undo();
    expect((await plan(copy.id)).deletion, isNotNull);
    expect(await plansIn('ppl'), hasLength(4));
  });

  test('a copy of a plan without a folder', () async {
    await store.binFolder('holiday');
    await store.bringBack('cut');
    await store.bringBack('first');
    await store.copyPlan('cut', nameOf: (name, number) => '$name $number');
    expect(
      [for (final it in (await store.read()).withoutFolder) it.plan.name],
      ['Summer cut', 'Summer cut 1', 'My first plan'],
    );
  });
}
