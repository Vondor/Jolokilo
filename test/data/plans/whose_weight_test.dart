// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// "Use this weight in all my plans" and whose weight it is: every weight is
/// the user's, also one without a time, as the app has always stored those that
/// came by themselves; except the marked ones from a friend's file.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/share/share_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/plans/starter_plans.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';

import '../../plans/editor/samples.dart';
import '../../support/services.dart';
import '../backup/support.dart';
import '../support.dart' show openerFor;

const _friends = SharedPlans(
  plans: [
    SharedPlan('Strong', [
      SharedExercise(
        ListedShared('bench_press'),
        goals: SetGoals.same(3, Effort(weightGrams: 200000, reps: 3)),
        restSeconds: 60,
      ),
    ]),
  ],
);

void main() {
  late Directory folder;
  late AppServices services;
  late JolokiloDatabase database;
  late PlanEditor editor;
  late PlanStore store;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder);
    database = services.database;
    editor = PlanEditor(database);
    store = PlanStore(database);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<PlanExercise> row(String id, {JolokiloDatabase? of}) async =>
      (await (of ?? database).read.one(PlanExercises.table, id))!;

  Future<void> change(String id, {int? grams, int? reps, bool? inAll}) async {
    final old = await row(id);
    await editor.changeExercise(
      PlanExercise(
        id: id,
        planId: old.planId,
        exerciseId: old.exerciseId,
        position: old.position,
        sets: old.sets,
        target: Effort(
          weightGrams: grams ?? old.target.weightGrams,
          reps: reps ?? old.target.reps,
        ),
        restSeconds: old.restSeconds,
        weightInAllPlans: inAll ?? old.weightInAllPlans,
      ),
    );
  }

  /// What a new place of bench press gets; it is gone again afterwards.
  Future<int?> next({JolokiloDatabase? of}) async {
    final its = PlanEditor(of ?? database);
    await its.addExercise('empty', 'bench_press', id: 'next');
    final grams = (await row('next', of: of)).target.weightGrams;
    await its.removeExercise('next');
    return grams;
  }

  /// 82.5 kg in one plan, and carried over into "kinds" without a time.
  Future<void> carryOver() async {
    await database.write(fillEditorPlans);
    await store.binPlan('full');
    await change('push_bench_press', grams: 82500, inAll: true);
    await editor.addExercise('kinds', 'bench_press', id: 'carried');
    final carried = await row('carried');
    expect(carried.target.weightGrams, 82500);
    expect(carried.numbersChanged, isNull);
  }

  Future<PlanExercise> addFriends() async {
    final (:name, undo: _, current: _) = await ShareStore(database)
        .add(_friends);
    final plan = (await database.read.all(
      Plans.table,
      where: [Plans.name(name)],
    )).single;
    final his = (await database.read.all(
      PlanExercises.table,
      where: [PlanExercises.planId(plan.id)],
    )).single;
    expect(his.hasFriendsWeight, isTrue);
    return his;
  }

  group('a weight that was carried over is given on', () {
    for (final (name, act) in <(String, Future<void> Function())>[
      (
        'with the first plan in the bin',
        () async => await store.binPlan('push'),
      ),
      ('in the archive', () async => await store.archivePlan('push')),
      (
        'without the exercise',
        () async => await editor.removeExercise('push_bench_press'),
      ),
    ]) {
      test(name, () async {
        await carryOver();
        await act();
        expect(await next(), 82500);
      });
    }

    test('and is more than one that was made lighter', () async {
      await carryOver();
      await change('push_bench_press', grams: 80000);
      expect(await next(), 82500);
    });

    test('to new starter plans after the first ones are in the bin', () async {
      Future<Map<String, PlanExercise>> make(StarterChoice choice) async {
        final made = await store.addStarterPlans(
          choice,
          folderName: choice.name,
          nameOf: (it) => it.name,
        );
        final folder = (await database.read.all(
          Folders.table,
          where: [Folders.name(made.folder)],
        )).single;
        return {
          for (final plan in await database.read.all(
            Plans.table,
            where: [Plans.folderId(folder.id)],
          ))
            for (final it in await database.read.all(
              PlanExercises.table,
              where: [PlanExercises.planId(plan.id)],
            ))
              it.exerciseId: it,
        };
      }

      final first = await make(StarterChoice.fullBody);
      var grams = 20000;
      for (final it in first.values) {
        await change(it.id, grams: grams += 2500, inAll: true);
      }
      final second = await make(StarterChoice.upperLower);
      final plan = (await database.read.one(
        Plans.table,
        first.values.first.planId,
      ))!;
      await store.binFolder(plan.folderId!);
      final third = await make(StarterChoice.pushPullLegs);
      var both = 0;
      for (final MapEntry(key: exercise, value: it) in third.entries) {
        final known = second[exercise]?.target.weightGrams;
        if (known == null) continue;
        both++;
        expect(it.target.weightGrams, known, reason: exercise);
      }
      expect(both, greaterThan(3));
    });
  });

  test("a friend's weight loses against any of the user's", () async {
    await carryOver();
    final his = await addFriends();
    expect(await next(), 82500);
    await store.binPlan('push');
    await change('carried', grams: 40000);
    expect(await next(), 40000);
    // Also if the user's stands beside it, in the same plan.
    await editor.removeExercise('carried');
    expect(await next(), isNull);
    await editor.addExercise(his.planId, 'bench_press', id: 'beside');
    await change('beside', grams: 30000);
    expect(await next(), 30000);
    // Another number of sets does not make it the user's, other numbers do.
    await editor.changeExercise(
      PlanExercise(
        id: his.id,
        planId: his.planId,
        exerciseId: his.exerciseId,
        position: his.position,
        sets: his.sets + 1,
        target: his.target,
        restSeconds: 90,
        weightInAllPlans: true,
      ),
    );
    expect(await next(), 30000);
    await change(his.id, grams: 100000);
    expect((await row(his.id)).hasFriendsWeight, isFalse);
    expect(await next(), 100000);
  });

  test("a friend's weight is still his after the bin, and is no date in a "
      'workout or a file', () async {
    await carryOver();
    final his = await addFriends();
    await store.binPlan(his.planId);
    final things = BinStore(database);
    await (await store.binPlan('push'))();
    await things.bringBack(
      (await things.read()).things.firstWhere(
        (it) => it.key.contains(his.planId),
      ),
    );
    expect((await row(his.id)).hasFriendsWeight, isTrue);
    expect(await next(), 82500);

    await WorkoutService(database).start(his.planId, nameOf: (it) => it.id);
    final planned = (await database.read.all(WorkoutExercises.table))
        .single
        .planned!;
    expect(planned.target.weightGrams, 200000);
    expect(planned.numbersChanged, isNull);

    final file = File('${folder.path}/export.json');
    await writeExport(
      database,
      file: file,
      exercises: await services.exerciseList,
      language: 'en',
      now: DateTime.now(),
    );
    final text = file.readAsStringSync();
    expect(text, isNot(contains('1900-01-01')));
    final rows = (jsonDecode(text) as Map)['plan_exercises'] as List;
    final written = rows.cast<Map<String, Object?>>().singleWhere(
      (it) => it['id'] == his.id,
    );
    expect(written['weight_g'], 200000);
    expect(written, containsPair('weight_changed_at', null));
  });

  test('a backup keeps whose weight it is', () async {
    await carryOver();
    final his = await addFriends();
    await store.binPlan('push');
    final place = MemoryPlace();
    final run = await backupsOf(
      folder,
      database,
    ).backUp(place, placeName: 'folder');
    expect(run.failure, isNull, reason: '$problems');

    final phone = Directory.systemTemp.createTempSync('jolokilo');
    addTearDown(() => phone.deleteSync(recursive: true));
    final backups = backupsOf(phone, await openerFor(phone).open());
    await backups.restore(
      await backups.prepare(place, place.files.keys.single),
    );
    final restored = await openerFor(phone).open();
    addTearDown(restored.close);
    expect((await row('carried', of: restored)).numbersChanged, isNull);
    expect((await row(his.id, of: restored)).hasFriendsWeight, isTrue);
    expect(await next(of: restored), 82500);
  });
}
