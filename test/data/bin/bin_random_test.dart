// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/cardio/cardio_store.dart';
import 'package:jolokilo/data/columns.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/bin/bin_content.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../support.dart';
import 'support.dart';

/// Which row a row belongs to and goes with, besides its own.
const _parents = {
  'plan_exercise': ('plan', 'plan_id'),
  'exercise_muscle': ('exercise', 'exercise_id'),
  'workout_exercise': ('workout', 'workout_id'),
  'workout_exercise_muscle': ('workout_exercise', 'workout_exercise_id'),
  'logged_set': ('workout_exercise', 'workout_exercise_id'),
};

/// Only these may differ in a row that is still there.
const _mayChange = {
  'deleted_utc_ms', 'deleted_with',
  // A folder comes back without "Training now", a plan without its folder if
  // that is gone; and a set counts as warm-up or not by the sets beside it.
  'is_current', 'folder_id', 'is_warmup',
};

void main() {
  // Delete, bring back, wait, set the clock wrong and right, erase: whatever
  // happens, a row is as it was, or it was in the bin for 28 real days, or the
  // user emptied the bin.
  for (var seed = 1; seed <= 8; seed++) {
    test('anything in any order, $seed', () async {
      await _anything(Random(seed));
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}

Future<void> _anything(Random random) async {
  final folder = Directory.systemTemp.createTempSync('jolokilo');
  final database = await openerFor(folder).open();
  await addTraining(database);
  await database.write((writer) async {
    for (var i = 0; i < 3; i++) {
      await writer.add(
        Folders.table,
        Folder(id: 'f$i', name: 'Folder $i', position: i + 1),
      );
      await writer.add(
        Exercises.table,
        Exercise(id: 'own$i', ownName: 'Own $i', kind: ExerciseKind.seconds),
      );
      for (var j = 0; j < 2; j++) {
        await writer.add(
          Plans.table,
          Plan(
            id: 'p$i$j',
            folderId: 'f$i',
            name: 'Plan $i $j',
            position: j,
            created: utc('2026-10-02T12:00:00'),
          ),
        );
        await writer.add(
          PlanExercises.table,
          PlanExercise(
            id: 'p$i$j own',
            planId: 'p$i$j',
            exerciseId: 'own${random.nextInt(i + 1)}',
            position: 0,
            sets: 3,
            target: const Effort(seconds: 30),
            restSeconds: 60,
          ),
        );
      }
    }
  });

  final original = await rowsOf(database);
  final clock = Clock(today);
  var realTime = today.utc;
  // How far the clock of the phone is from the right time.
  var wrongBy = Duration.zero;
  void wait(Duration time) {
    realTime = realTime.add(time);
    clock.now = Moment(realTime.add(wrongBy), offsetMinutes: 60);
  }

  final bin = BinStore(database, now: clock.call);
  final plans = PlanStore(database, now: clock.call);
  final workouts = WorkoutService(database, now: clock.call);
  final cardio = CardioStore(database, now: clock.call);

  /// Every row in the bin: with what it went, and when it really was.
  final deleted = <String, ({String thing, DateTime time})>{};
  final erased = <String>{};

  String? parentOf(String key) {
    final table = key.split(' ').first;
    final parent = _parents[table];
    return parent == null ? null : '${parent.$1} ${original[key]![parent.$2]}';
  }

  /// With everything it belongs to.
  Iterable<String> withParents(String key) sync* {
    for (String? it = key; it != null; it = parentOf(it)) {
      yield it;
    }
  }

  List<String> setsOf(String workout) => [
    for (final key in original.keys)
      if (key.startsWith('logged_set ') && withParents(key).contains(workout))
        key,
  ];

  /// Whether the row of a table with a bin is in it. The others have none.
  bool isLiving(Map<String, Columns> rows, String key) =>
      rows[key] != null && rows[key]!['deleted_utc_ms'] == null;

  /// [mayErase]: the user said so.
  Future<void> check({bool mayErase = false}) async {
    final rows = await rowsOf(database);
    expect(original.keys, containsAll(rows.keys));
    for (final MapEntry(:key, :value) in original.entries) {
      final row = rows[key];
      final isGone = row == null || row['deleted_with'] == Deletion.erased;
      if (!isGone) {
        expect(erased, isNot(contains(key)));
        for (final column in value.keys) {
          if (_mayChange.contains(column)) continue;
          // Where a plan stands is new if it came back without its folder.
          if (column == 'position' && row['folder_id'] != value['folder_id']) {
            continue;
          }
          expect(row[column], value[column], reason: '$key $column');
        }
        if (value.containsKey('deleted_utc_ms')) {
          expect(
            row['deleted_utc_ms'] != null,
            deleted.containsKey(key),
            reason: key,
          );
        }
        continue;
      }
      if (!erased.add(key)) continue;
      // Somebody deleted it, or what it belongs to, long enough ago. A workout
      // also goes with the last of its sets.
      bool isOver(String key) => switch (deleted[key]) {
        null => false,
        _ when mayErase => true,
        final it => realTime.difference(it.time) >= const Duration(days: 28),
      };
      expect(
        withParents(key).any(
          (it) =>
              isOver(it) ||
              it.startsWith('workout ') &&
                  setsOf(it).every((it) => erased.contains(it) || isOver(it)),
        ),
        isTrue,
        reason: '$key was erased early',
      );
    }
    deleted.removeWhere((key, _) => erased.contains(key));
  }

  Future<void> delete() async {
    final rows = await rowsOf(database);
    final living = [
      for (final key in original.keys)
        if (key.startsWith(
              RegExp('(folder|plan|exercise|workout|logged_set|cardio_entry) '),
            ) &&
            withParents(key).every(
              (it) =>
                  isLiving(rows, it) ||
                  rows[it] != null && !rows[it]!.containsKey('deleted_utc_ms'),
            ) &&
            (rows[key]!['own_name'] != null || !key.startsWith('exercise ')))
          key,
    ];
    if (living.isEmpty) return;
    // Every kind as often, or it would be nothing but sets.
    final kinds = {for (final it in living) it.split(' ').first}.toList();
    final kind = kinds[random.nextInt(kinds.length)];
    final ofKind = [...living.where((it) => it.startsWith('$kind '))];
    final key = ofKind[random.nextInt(ofKind.length)];
    final id = key.substring(kind.length + 1);
    final gone = [key];
    switch (kind) {
      case 'folder':
        gone.addAll([
          for (final it in living)
            if (it.startsWith('plan ') && rows[it]!['folder_id'] == id) it,
        ]);
        await plans.binFolder(id);
      case 'plan':
        await plans.binPlan(id);
      case 'exercise':
        await database.binOwnExercise(id, now: clock.now.utc);
      case 'workout':
        await workouts.remove(id);
      case 'logged_set':
        await workouts.removeSet(id);
      case 'cardio_entry':
        await cardio.remove(id);
    }
    for (final it in gone) {
      deleted[it] = (thing: key, time: realTime);
    }
  }

  Future<void> bringBack(BinThing thing) async {
    final before = await rowsOf(database);
    final back = await bin.bringBack(thing);
    expect(back, isNotNull);
    final its = {
      for (final MapEntry(:key, :value) in deleted.entries)
        if (value.thing == thing.key) key: value,
    };
    deleted.removeWhere((_, it) => it.thing == thing.key);
    if (thing is BinSet) {
      // Its workout comes with the first set.
      deleted.remove('workout ${thing.workout.id}');
    }
    await check();
    if (random.nextInt(3) > 0) return;
    // "Undo" is as if nothing had happened, but for when it was deleted.
    await back!.undo();
    final after = await rowsOf(database);
    for (final rows in [before, after]) {
      for (final MapEntry(:key, :value) in rows.entries) {
        if (value.containsKey('deleted_utc_ms')) {
          rows[key] = {
            ...value,
            'deleted_utc_ms': value['deleted_utc_ms'] != null,
          };
        }
      }
    }
    if (thing is BinSet) {
      // Removed once more.
      deleted[thing.key] = (thing: thing.key, time: realTime);
    } else {
      expect(after, before);
      deleted.addAll(its);
    }
  }

  var erasings = 0;
  for (var step = 0; step < 150; step++) {
    switch (random.nextInt(12)) {
      case < 4:
        await delete();
      case < 6:
        final things = (await bin.read()).things;
        if (things.isEmpty) break;
        await bringBack(things[random.nextInt(things.length)]);
      case < 10:
        final story = await storyOf(database);
        for (var i = random.nextInt(8); i >= 0; i--) {
          wait(Duration(minutes: random.nextInt(3 * 24 * 60)));
          await bin.look();
        }
        expect(await storyOf(database), story);
      case 10:
        // Wrong, or right again.
        final years = Duration(days: random.nextInt(4000));
        wrongBy = wrongBy != Duration.zero
            ? Duration.zero
            : random.nextBool()
            ? years
            : -years;
        wait(const Duration(minutes: 1));
        await bin.look();
      case 11 when random.nextInt(4) == 0:
        final story = await storyOf(database);
        await bin.empty(await bin.read());
        await check(mayErase: true);
        expect(await storyOf(database), story);
    }
    final before = erased.length;
    await check();
    if (erased.length > before) erasings++;
  }
  expect(erasings, greaterThan(0));

  // Whatever is still in the bin can come back.
  for (
    var things = (await bin.read()).things;
    things.isNotEmpty;
    things = (await bin.read()).things
  ) {
    await bringBack(things[random.nextInt(things.length)]);
  }
  expect(deleted, isEmpty);
  await database.close();
  folder.deleteSync(recursive: true);
}
