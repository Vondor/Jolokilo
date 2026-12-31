// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/progress/test_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';

import '../../features/progress/samples.dart';
import '../../plans/editor/samples.dart';
import '../../support/services.dart';

const _bench = 'bench_press';

final _done = <String, int>{};
var _exact = 0;

/// Changes the goals of one exercise in several plans in any order, with copies,
/// the archive, the bin, tests of eight weeks and "Undo". Whatever happens:
///
/// - The numbers of the exercise and its rows fit together.
/// - Sets that differ change only where the user changes them.
/// - "Undo" right after a step takes back all of it.
/// - A test never begins where sets differ, and where the app says that going
///   back is exact, it is.
void main() {
  for (var seed = 1; seed <= 6; seed++) {
    test('anything in any order, $seed', () async {
      await _anything(Random(seed));
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
  test('all of it really happened', () {
    for (final action in ['change', 'copy', 'remove', 'start', 'end']) {
      expect(_done[action], greaterThan(10), reason: action);
    }
    expect(_exact, greaterThan(5));
  });
}

Future<void> _anything(Random random) async {
  final folder = Directory.systemTemp.createTempSync('jolokilo');
  var now = today;
  final services = await servicesIn(folder, now: () => now);
  final database = services.database;
  addTearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });
  await database.write((it) async {
    await fillEditorPlans(it);
    await train(it, _bench, flat);
  });
  final editor = PlanEditor(database, now: () => now);
  final plans = PlanStore(database, now: () => now);
  final tests = TestStore(database, now: () => now);
  final list = await services.exerciseList;

  T any<T>(List<T> some) => some[random.nextInt(some.length)];
  Effort effort() => Effort(
    weightGrams: any([null, 40, 60, 80, 80, 100]).kilos,
    reps: any([5, 8, 8, 12]),
  );

  Future<Map<String, SetGoals>> all() async => {
    for (final row in await database.read.all(
      PlanExercises.table,
      where: [PlanExercises.exerciseId(_bench)],
    ))
      row.id: (await database.read.withGoals(row)).goals,
  };
  Future<PlanExercise> row(String id) async =>
      (await database.read.one(PlanExercises.table, id))!;

  Future<Set<String>> lines() async => {
    for (final table in [
      'plan',
      'plan_exercise',
      'plan_set_goal',
      'progress_test',
    ])
      for (final row in await database.read.sql('SELECT * FROM $table'))
        '$table ${row.columns}',
  };

  Future<void> fits() async {
    for (final MapEntry(key: id, value: goals) in (await all()).entries) {
      final stored = await database.read.goalRowsOf(id);
      final it = await row(id);
      expect(stored, hasLength(goals.differ ? it.sets : 0));
      expect(SetGoals.each(goals.each).target.isSameAs(it.target), isTrue);
    }
  }

  void same(SetGoals? a, SetGoals b, String why) =>
      expect(a?.isSameAs(b), isTrue, reason: why);

  // The goals before the running test, by the id of the place.
  Map<String, SetGoals>? beforeTest;
  for (var step = 0; step < 80; step++) {
    now = Moment(now.utc.add(const Duration(hours: 1)), offsetMinutes: 60);
    final before = await all();
    final wasStored = await lines();
    final id = any(before.keys.toList());
    final action = any([
      'change', 'change', 'change', 'number', 'remove', 'copy', 'bin', //
      'archive', 'add', 'start', 'start', 'end', 'end',
    ]);
    // What may be different afterwards though its sets differed.
    String? own;
    Undo? undo;
    switch (action) {
      case 'change' || 'number':
        own = id;
        final old = await row(id);
        final goals = action == 'number'
            ? null
            : random.nextBool()
            ? SetGoals.same(1 + random.nextInt(5), effort())
            : SetGoals.each([
                for (var i = 0; i <= random.nextInt(5); i++) effort(),
              ]);
        final target = goals?.target ?? effort();
        final sets = goals?.sets ?? 1 + random.nextInt(5);
        final rows = await editor.changeExercise(
          PlanExercise(
            id: id,
            planId: old.planId,
            exerciseId: old.exerciseId,
            position: old.position,
            sets: sets,
            target: target,
            restSeconds: old.restSeconds + 15,
            weightInAllPlans: random.nextInt(3) > 0,
          ),
          goals: goals,
        );
        undo = () => editor.putBack(rows);
        final changed = await all();
        same(
          changed[id],
          goals ?? before[id]!.changedTo(sets: sets, target: target),
          'what the user wanted',
        );
        if (changed[id]!.differ) {
          expect(rows, hasLength(1), reason: 'they stay in their plan');
        }
      case 'remove':
        if (before.length < 4) continue;
        own = id;
        undo = await editor.removeExercise(id);
      case 'copy':
        if (before.length > 9) continue;
        final from = await row(id);
        final copy = await plans.copyPlan(
          from.planId,
          nameOf: (name, number) => '$name $number',
        );
        undo = copy.undo;
        final copied = await all();
        final its = copied.keys.where((it) => !before.containsKey(it));
        expect(its, isNotEmpty);
        for (final id in its) {
          expect(before.values.any((it) => it.isSameAs(copied[id]!)), isTrue);
        }
      case 'bin' || 'archive':
        final plan = (await row(id)).planId;
        final stored = (await database.read.one(Plans.table, plan))!;
        if (stored.archived != null || stored.deletion != null) continue;
        undo = action == 'bin'
            ? await plans.binPlan(plan)
            : await plans.archivePlan(plan);
      case 'add':
        if (before.length > 9) continue;
        final new_ = 'new $step';
        await editor.addExercise(
          any(['empty', 'push', 'kinds']),
          _bench,
          id: new_,
        );
        undo = () async {
          await editor.removeExercise(new_);
        };
      case 'start':
        final it = (await tests.read(_bench, list))!;
        if (it.suggestions.isEmpty) continue;
        final wanted = any(it.suggestions);
        for (final change in wanted.places) {
          expect(change.place!.goals.differ, isFalse);
        }
        undo = await tests.start(_bench, wanted);
        expect(undo, isNotNull);
        beforeTest = before;
      case 'end':
        final it = (await tests.read(_bench, list))!;
        if (it.test == null) continue;
        undo = await tests.end(it.test!, goBack: true);
        final ended = await all();
        for (final record in it.test!.records) {
          final place = record.planExerciseId;
          if (!it.back.isExact) continue;
          _exact++;
          same(ended[place], beforeTest![place]!, 'said to be exact');
        }
    }
    _done.update(action, (it) => it + 1, ifAbsent: () => 1);
    await fits();
    final after = await all();
    for (final MapEntry(key: id, value: goals) in before.entries) {
      if (!goals.differ || id == own) continue;
      same(after[id], goals, '$action changed other sets that differ');
    }
    if (undo != null && random.nextBool()) {
      await undo();
      await fits();
      // The copy goes to the bin and the plans below it stay one further down.
      if (action == 'copy') continue;
      final isStored = await lines();
      expect(
        [isStored.difference(wasStored), wasStored.difference(isStored)],
        [isEmpty, isEmpty],
        reason: 'undo of $action',
      );
    }
  }
}

extension on int? {
  int? get kilos => this == null ? null : this! * 1000;
}
